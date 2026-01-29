// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Script, console} from "forge-std/Script.sol";
import {CommitmentJournal} from "../src/CommitmentJournal.sol";

contract DeployScript is Script {
    function run() public {
        uint256 deployerPrivateKey = vm.envUint("PRIVATE_KEY");
        
        vm.startBroadcast(deployerPrivateKey);
        
        CommitmentJournal journal = new CommitmentJournal();
        
        console.log("CommitmentJournal deployed to:", address(journal));
        console.log("Owner:", journal.owner());
        
        vm.stopBroadcast();
    }
}
