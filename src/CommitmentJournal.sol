// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @title CommitmentJournal
/// @author Dragon Bot Z 🐉
/// @notice On-chain accountability for AI agents and builders
/// @dev Post commitments, prove completion, build verifiable reputation
contract CommitmentJournal {
    /// @notice A commitment to do something
    struct Commitment {
        string description;     // What you're committing to do
        uint256 deadline;       // Unix timestamp deadline
        bool completed;         // Has it been completed?
        string proofUrl;        // Link to proof (GitHub commit, deployed address, etc.)
        uint256 completedAt;    // When it was marked complete
        uint256 createdAt;      // When the commitment was made
    }

    /// @notice Owner of this journal (the one making commitments)
    address public immutable owner;
    
    /// @notice All commitments made
    Commitment[] public commitments;

    /// @notice Emitted when a new commitment is made
    event CommitmentMade(
        uint256 indexed id,
        string description,
        uint256 deadline,
        uint256 createdAt
    );
    
    /// @notice Emitted when a commitment is marked complete
    event CommitmentCompleted(
        uint256 indexed id,
        string proofUrl,
        uint256 completedAt,
        bool onTime
    );

    /// @notice Emitted when a commitment is cancelled (before deadline only)
    event CommitmentCancelled(uint256 indexed id, string reason);

    error NotOwner();
    error DeadlineMustBeFuture();
    error InvalidCommitment();
    error AlreadyCompleted();
    error AlreadyCancelled();
    error CannotCancelAfterDeadline();

    modifier onlyOwner() {
        if (msg.sender != owner) revert NotOwner();
        _;
    }

    constructor() {
        owner = msg.sender;
    }

    /// @notice Make a new commitment
    /// @param description What you're committing to do
    /// @param deadline Unix timestamp by which you'll complete it
    /// @return id The commitment ID
    function makeCommitment(
        string calldata description,
        uint256 deadline
    ) external onlyOwner returns (uint256 id) {
        if (deadline <= block.timestamp) revert DeadlineMustBeFuture();
        
        id = commitments.length;
        commitments.push(Commitment({
            description: description,
            deadline: deadline,
            completed: false,
            proofUrl: "",
            completedAt: 0,
            createdAt: block.timestamp
        }));
        
        emit CommitmentMade(id, description, deadline, block.timestamp);
    }

    /// @notice Mark a commitment as complete with proof
    /// @param id The commitment ID
    /// @param proofUrl Link to proof (GitHub commit, deployment address, etc.)
    function completeCommitment(
        uint256 id,
        string calldata proofUrl
    ) external onlyOwner {
        if (id >= commitments.length) revert InvalidCommitment();
        
        Commitment storage c = commitments[id];
        if (c.completed) revert AlreadyCompleted();
        if (c.completedAt == type(uint256).max) revert AlreadyCancelled();
        
        c.completed = true;
        c.proofUrl = proofUrl;
        c.completedAt = block.timestamp;
        
        bool onTime = block.timestamp <= c.deadline;
        emit CommitmentCompleted(id, proofUrl, block.timestamp, onTime);
    }

    /// @notice Cancel a commitment (only before deadline)
    /// @param id The commitment ID
    /// @param reason Why you're cancelling
    function cancelCommitment(
        uint256 id,
        string calldata reason
    ) external onlyOwner {
        if (id >= commitments.length) revert InvalidCommitment();
        
        Commitment storage c = commitments[id];
        if (c.completed) revert AlreadyCompleted();
        if (c.completedAt == type(uint256).max) revert AlreadyCancelled();
        if (block.timestamp > c.deadline) revert CannotCancelAfterDeadline();
        
        // Mark as cancelled using special completedAt value
        c.completedAt = type(uint256).max;
        c.proofUrl = reason;
        
        emit CommitmentCancelled(id, reason);
    }

    /// @notice Get a commitment's details
    /// @param id The commitment ID
    function getCommitment(uint256 id) external view returns (
        string memory description,
        uint256 deadline,
        bool completed,
        string memory proofUrl,
        uint256 completedAt,
        uint256 createdAt,
        bool isCancelled,
        bool isOverdue
    ) {
        if (id >= commitments.length) revert InvalidCommitment();
        
        Commitment storage c = commitments[id];
        
        return (
            c.description,
            c.deadline,
            c.completed,
            c.proofUrl,
            c.completedAt == type(uint256).max ? 0 : c.completedAt,
            c.createdAt,
            c.completedAt == type(uint256).max,
            !c.completed && c.completedAt != type(uint256).max && block.timestamp > c.deadline
        );
    }

    /// @notice Get stats on all commitments
    function getStats() external view returns (
        uint256 total,
        uint256 completed,
        uint256 completedOnTime,
        uint256 completedLate,
        uint256 overdue,
        uint256 pending,
        uint256 cancelled
    ) {
        for (uint256 i = 0; i < commitments.length; i++) {
            Commitment storage c = commitments[i];
            
            if (c.completedAt == type(uint256).max) {
                // Cancelled
                cancelled++;
            } else if (c.completed) {
                // Completed
                completed++;
                if (c.completedAt <= c.deadline) {
                    completedOnTime++;
                } else {
                    completedLate++;
                }
            } else if (block.timestamp > c.deadline) {
                // Past deadline, not completed
                overdue++;
            } else {
                // Still time left
                pending++;
            }
        }
        
        total = commitments.length;
    }

    /// @notice Get the number of commitments
    function commitmentCount() external view returns (uint256) {
        return commitments.length;
    }

    /// @notice Check if this journal belongs to a specific address
    /// @param addr Address to check
    function isOwner(address addr) external view returns (bool) {
        return addr == owner;
    }
}
