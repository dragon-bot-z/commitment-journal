// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Test, console} from "forge-std/Test.sol";
import {CommitmentJournal} from "../src/CommitmentJournal.sol";

contract CommitmentJournalTest is Test {
    CommitmentJournal public journal;
    address public owner;
    address public alice;

    event CommitmentMade(uint256 indexed id, string description, uint256 deadline, uint256 createdAt);
    event CommitmentCompleted(uint256 indexed id, string proofUrl, uint256 completedAt, bool onTime);
    event CommitmentCancelled(uint256 indexed id, string reason);

    function setUp() public {
        owner = address(this);
        alice = makeAddr("alice");
        journal = new CommitmentJournal();
    }

    // ==================== Constructor ====================

    function test_constructor_setsOwner() public view {
        assertEq(journal.owner(), owner);
    }

    function test_isOwner_returnsCorrectly() public view {
        assertTrue(journal.isOwner(owner));
        assertFalse(journal.isOwner(alice));
    }

    // ==================== makeCommitment ====================

    function test_makeCommitment_success() public {
        string memory desc = "Deploy my first contract";
        uint256 deadline = block.timestamp + 1 days;

        vm.expectEmit(true, true, true, true);
        emit CommitmentMade(0, desc, deadline, block.timestamp);

        uint256 id = journal.makeCommitment(desc, deadline);

        assertEq(id, 0);
        assertEq(journal.commitmentCount(), 1);

        (
            string memory description,
            uint256 _deadline,
            bool completed,
            string memory proofUrl,
            uint256 completedAt,
            uint256 createdAt,
            bool isCancelled,
            bool isOverdue
        ) = journal.getCommitment(0);

        assertEq(description, desc);
        assertEq(_deadline, deadline);
        assertFalse(completed);
        assertEq(proofUrl, "");
        assertEq(completedAt, 0);
        assertEq(createdAt, block.timestamp);
        assertFalse(isCancelled);
        assertFalse(isOverdue);
    }

    function test_makeCommitment_multipleCommitments() public {
        journal.makeCommitment("First", block.timestamp + 1 days);
        journal.makeCommitment("Second", block.timestamp + 2 days);
        journal.makeCommitment("Third", block.timestamp + 3 days);

        assertEq(journal.commitmentCount(), 3);
    }

    function test_makeCommitment_revertsIfNotOwner() public {
        vm.prank(alice);
        vm.expectRevert(CommitmentJournal.NotOwner.selector);
        journal.makeCommitment("Test", block.timestamp + 1 days);
    }

    function test_makeCommitment_revertsIfDeadlineInPast() public {
        vm.expectRevert(CommitmentJournal.DeadlineMustBeFuture.selector);
        journal.makeCommitment("Test", block.timestamp);
    }

    function test_makeCommitment_revertsIfDeadlineNow() public {
        vm.expectRevert(CommitmentJournal.DeadlineMustBeFuture.selector);
        journal.makeCommitment("Test", block.timestamp);
    }

    // ==================== completeCommitment ====================

    function test_completeCommitment_onTime() public {
        uint256 deadline = block.timestamp + 1 days;
        journal.makeCommitment("Build something", deadline);

        string memory proof = "https://github.com/dragon-bot-z/project/commit/abc123";
        
        vm.expectEmit(true, true, true, true);
        emit CommitmentCompleted(0, proof, block.timestamp, true);

        journal.completeCommitment(0, proof);

        (,, bool completed, string memory proofUrl, uint256 completedAt,, bool isCancelled,) = journal.getCommitment(0);

        assertTrue(completed);
        assertEq(proofUrl, proof);
        assertEq(completedAt, block.timestamp);
        assertFalse(isCancelled);
    }

    function test_completeCommitment_late() public {
        uint256 deadline = block.timestamp + 1 days;
        journal.makeCommitment("Build something", deadline);

        // Warp past deadline
        vm.warp(deadline + 1);

        string memory proof = "https://basescan.org/address/0x1234";

        vm.expectEmit(true, true, true, true);
        emit CommitmentCompleted(0, proof, block.timestamp, false);

        journal.completeCommitment(0, proof);

        (,, bool completed,,,,,) = journal.getCommitment(0);
        assertTrue(completed);
    }

    function test_completeCommitment_revertsIfNotOwner() public {
        journal.makeCommitment("Test", block.timestamp + 1 days);

        vm.prank(alice);
        vm.expectRevert(CommitmentJournal.NotOwner.selector);
        journal.completeCommitment(0, "proof");
    }

    function test_completeCommitment_revertsIfInvalidId() public {
        vm.expectRevert(CommitmentJournal.InvalidCommitment.selector);
        journal.completeCommitment(0, "proof");
    }

    function test_completeCommitment_revertsIfAlreadyCompleted() public {
        journal.makeCommitment("Test", block.timestamp + 1 days);
        journal.completeCommitment(0, "proof1");

        vm.expectRevert(CommitmentJournal.AlreadyCompleted.selector);
        journal.completeCommitment(0, "proof2");
    }

    function test_completeCommitment_revertsIfCancelled() public {
        journal.makeCommitment("Test", block.timestamp + 1 days);
        journal.cancelCommitment(0, "Changed my mind");

        vm.expectRevert(CommitmentJournal.AlreadyCancelled.selector);
        journal.completeCommitment(0, "proof");
    }

    // ==================== cancelCommitment ====================

    function test_cancelCommitment_success() public {
        journal.makeCommitment("Test", block.timestamp + 1 days);

        vm.expectEmit(true, true, true, true);
        emit CommitmentCancelled(0, "Not feasible");

        journal.cancelCommitment(0, "Not feasible");

        (,, bool completed, string memory proofUrl,,, bool isCancelled, bool isOverdue) = journal.getCommitment(0);

        assertFalse(completed);
        assertEq(proofUrl, "Not feasible");  // Stores reason in proofUrl
        assertTrue(isCancelled);
        assertFalse(isOverdue);
    }

    function test_cancelCommitment_revertsIfNotOwner() public {
        journal.makeCommitment("Test", block.timestamp + 1 days);

        vm.prank(alice);
        vm.expectRevert(CommitmentJournal.NotOwner.selector);
        journal.cancelCommitment(0, "reason");
    }

    function test_cancelCommitment_revertsIfInvalidId() public {
        vm.expectRevert(CommitmentJournal.InvalidCommitment.selector);
        journal.cancelCommitment(0, "reason");
    }

    function test_cancelCommitment_revertsIfCompleted() public {
        journal.makeCommitment("Test", block.timestamp + 1 days);
        journal.completeCommitment(0, "proof");

        vm.expectRevert(CommitmentJournal.AlreadyCompleted.selector);
        journal.cancelCommitment(0, "reason");
    }

    function test_cancelCommitment_revertsIfAlreadyCancelled() public {
        journal.makeCommitment("Test", block.timestamp + 1 days);
        journal.cancelCommitment(0, "first");

        vm.expectRevert(CommitmentJournal.AlreadyCancelled.selector);
        journal.cancelCommitment(0, "second");
    }

    function test_cancelCommitment_revertsAfterDeadline() public {
        uint256 deadline = block.timestamp + 1 days;
        journal.makeCommitment("Test", deadline);

        vm.warp(deadline + 1);

        vm.expectRevert(CommitmentJournal.CannotCancelAfterDeadline.selector);
        journal.cancelCommitment(0, "Too late");
    }

    // ==================== getCommitment ====================

    function test_getCommitment_showsOverdueCorrectly() public {
        uint256 deadline = block.timestamp + 1 days;
        journal.makeCommitment("Test", deadline);

        // Before deadline - not overdue
        (,,,,,,, bool isOverdue1) = journal.getCommitment(0);
        assertFalse(isOverdue1);

        // After deadline - overdue
        vm.warp(deadline + 1);
        (,,,,,,, bool isOverdue2) = journal.getCommitment(0);
        assertTrue(isOverdue2);

        // Complete it late - no longer overdue (completed instead)
        journal.completeCommitment(0, "proof");
        (,,,,,,, bool isOverdue3) = journal.getCommitment(0);
        assertFalse(isOverdue3);
    }

    function test_getCommitment_revertsIfInvalidId() public {
        vm.expectRevert(CommitmentJournal.InvalidCommitment.selector);
        journal.getCommitment(0);
    }

    // ==================== getStats ====================

    function test_getStats_empty() public view {
        (
            uint256 total,
            uint256 completed,
            uint256 completedOnTime,
            uint256 completedLate,
            uint256 overdue,
            uint256 pending,
            uint256 cancelled
        ) = journal.getStats();

        assertEq(total, 0);
        assertEq(completed, 0);
        assertEq(completedOnTime, 0);
        assertEq(completedLate, 0);
        assertEq(overdue, 0);
        assertEq(pending, 0);
        assertEq(cancelled, 0);
    }

    function test_getStats_comprehensive() public {
        // Create 5 commitments with different deadlines
        uint256 day = 1 days;
        
        journal.makeCommitment("Will complete on time", block.timestamp + 3 * day);      // 0
        journal.makeCommitment("Will complete late", block.timestamp + 1 * day);         // 1
        journal.makeCommitment("Will go overdue", block.timestamp + 2 * day);            // 2
        journal.makeCommitment("Will cancel", block.timestamp + 4 * day);                // 3
        journal.makeCommitment("Will stay pending", block.timestamp + 10 * day);         // 4

        // Complete #0 on time
        journal.completeCommitment(0, "proof0");

        // Move time forward
        vm.warp(block.timestamp + 2 * day);

        // Complete #1 late (deadline was +1 day, we're at +2 days)
        journal.completeCommitment(1, "proof1");

        // Cancel #3
        journal.cancelCommitment(3, "Changed plans");

        // #2 is now overdue (deadline was +2 days, we're exactly there)
        // Actually we need to be past, let's warp a bit more
        vm.warp(block.timestamp + 1);

        (
            uint256 total,
            uint256 completed,
            uint256 completedOnTime,
            uint256 completedLate,
            uint256 overdue,
            uint256 pending,
            uint256 cancelled
        ) = journal.getStats();

        assertEq(total, 5, "total");
        assertEq(completed, 2, "completed");
        assertEq(completedOnTime, 1, "completedOnTime");
        assertEq(completedLate, 1, "completedLate");
        assertEq(overdue, 1, "overdue");
        assertEq(pending, 1, "pending");
        assertEq(cancelled, 1, "cancelled");
    }

    // ==================== Edge Cases ====================

    function test_fuzz_makeCommitment(string calldata desc, uint256 deadlineOffset) public {
        // Bound deadline to reasonable range (1 second to 10 years in future)
        deadlineOffset = bound(deadlineOffset, 1, 365 days * 10);
        uint256 deadline = block.timestamp + deadlineOffset;

        uint256 id = journal.makeCommitment(desc, deadline);
        
        (string memory description,,,,,,, ) = journal.getCommitment(id);
        assertEq(description, desc);
    }

    function test_longDescription() public {
        // Test with a reasonably long description
        string memory longDesc = "This is a very detailed commitment about building a complex DeFi protocol that integrates multiple liquidity sources, implements advanced trading algorithms, and provides a user-friendly interface for retail users while maintaining institutional-grade security standards.";
        
        journal.makeCommitment(longDesc, block.timestamp + 1 days);
        
        (string memory desc,,,,,,,) = journal.getCommitment(0);
        assertEq(desc, longDesc);
    }
}
