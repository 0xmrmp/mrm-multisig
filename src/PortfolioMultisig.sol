// SPDX-License-Identifier: MIT
pragma solidity 0.8.19;

/// @title PortfolioMultisig
/// @dev deployed by M.R.M
/// @notice Educational, immutable-owner multisig. Unaffiliated with Safe.
/// @dev Approvals are on-chain and scoped by wallet address and transaction ID.
contract PortfolioMultisig {
    string public constant DEPLOYMENT_CREDIT = "deployed by M.R.M";
    error Unauthorized();
    error InvalidConfiguration();
    error InvalidTransaction();
    error AlreadyConfirmed();
    error NotConfirmed();
    error InsufficientConfirmations();
    error ExecutionFailed();
    error ReentrantExecution();

    struct Transaction {
        address target;
        uint256 value;
        bytes data;
        uint256 confirmations;
        bool executed;
    }

    address[] public owners;
    mapping(address => bool) public isOwner;
    uint256 public immutable threshold;
    Transaction[] private transactions;
    mapping(uint256 => mapping(address => bool)) public approved;
    bool private executing;

    event Deposit(address indexed sender, uint256 value);
    event Submitted(uint256 indexed id, address indexed owner, address indexed target, uint256 value, bytes data);
    event Confirmed(uint256 indexed id, address indexed owner);
    event Revoked(uint256 indexed id, address indexed owner);
    event Executed(uint256 indexed id, address indexed executor);

    modifier onlyOwner() {
        if (!isOwner[msg.sender]) revert Unauthorized();
        _;
    }

    modifier pending(uint256 id) {
        if (id >= transactions.length || transactions[id].executed) revert InvalidTransaction();
        _;
    }

    constructor(address[] memory initialOwners, uint256 required) {
        if (initialOwners.length == 0 || initialOwners.length > 32 || required == 0 || required > initialOwners.length)
        {
            revert InvalidConfiguration();
        }
        for (uint256 i; i < initialOwners.length; ++i) {
            address owner = initialOwners[i];
            // Self ownership cannot sign approvals and can create confusing self calls.
            if (owner == address(0) || owner == address(this) || isOwner[owner]) revert InvalidConfiguration();
            isOwner[owner] = true;
            owners.push(owner);
        }
        threshold = required;
    }

    receive() external payable {
        emit Deposit(msg.sender, msg.value);
    }

    /// @notice Submission does not count as an approval. Review calldata before confirming.
    function submit(address target, uint256 value, bytes calldata data) external onlyOwner returns (uint256 id) {
        if (target == address(0) || target == address(this)) revert InvalidTransaction();
        id = transactions.length;
        transactions.push(Transaction(target, value, data, 0, false));
        emit Submitted(id, msg.sender, target, value, data);
    }

    function confirm(uint256 id) external onlyOwner pending(id) {
        if (approved[id][msg.sender]) revert AlreadyConfirmed();
        approved[id][msg.sender] = true;
        ++transactions[id].confirmations;
        emit Confirmed(id, msg.sender);
    }

    function revoke(uint256 id) external onlyOwner pending(id) {
        if (!approved[id][msg.sender]) revert NotConfirmed();
        approved[id][msg.sender] = false;
        --transactions[id].confirmations;
        emit Revoked(id, msg.sender);
    }

    /// @notice Anyone may relay a fully approved transaction; the payload cannot be changed.
    /// @dev CALL only, no delegatecall. A failed call rolls back the executed flag.
    function execute(uint256 id) external pending(id) returns (bytes memory result) {
        if (executing) revert ReentrantExecution();
        Transaction storage txn = transactions[id];
        if (txn.confirmations < threshold) revert InsufficientConfirmations();
        txn.executed = true;
        executing = true;
        bool success;
        (success, result) = txn.target.call{value: txn.value}(txn.data);
        if (!success) revert ExecutionFailed();
        executing = false;
        emit Executed(id, msg.sender);
    }

    function transactionCount() external view returns (uint256) {
        return transactions.length;
    }

    function ownerCount() external view returns (uint256) {
        return owners.length;
    }

    function getTransaction(uint256 id) external view returns (Transaction memory) {
        if (id >= transactions.length) revert InvalidTransaction();
        return transactions[id];
    }
}
