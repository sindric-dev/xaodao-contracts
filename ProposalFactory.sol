// SPDX-License-Identifier: GPL-3.0
pragma solidity ^0.8.20;

import {Create2} from "@openzeppelin/contracts/utils/Create2.sol";
import {ERC1967Proxy} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";
import {XaoDaoProposal} from "./XaoDaoProposal.sol";
import {Admin} from "./Admin.sol";

/**
* @title ProposalFactory
* @author Alisha M. Rajan
* @author Sindric Solutions
*
* Factory contract for deploying UUPS proxies for XaoDaoProposal contracts.
* Each proxy represents a single governance proposal.
*/
contract ProposalFactory is Admin {
   ////////////////////
   // Errors         //
   ////////////////////

   /**
    * Error case when the contract is being deployed with the Router Contract as a zero address.
    */
   error ZeroAddress__CheckRouterContract();

   /**
    * Error case when the contract is being deployed with the Implementation Contract as a zero address.
    */
   error ZeroAddress__CheckImplementationContract();

   /**
    * Error case when the contract is being deployed with the Voting Token Contract as a zero address.
    */
   error ZeroAddress__CheckVotingTokenContract();

   ////////////////////
   // State Variables //
   ////////////////////

   address public s_ProposalImplementation;
   address public s_RouterContract;
   address public s_UpgradeAdmin;
   address public s_VotingToken;

   mapping(string proposalId => address proposalProxyAddress) public s_ProposalProxyAddress;

   ////////////////////
   // Events         //
   ////////////////////

   /**
   * @notice Emitted when a proposal proxy address is created.
   */
   event ProposalProxyAddressCreated(XaoDaoProposal proposalProxyAddress);

   //////////////////////
   // Functions        //
   //////////////////////

   constructor(address _proposalImplementation, address _routerContract, address _votingToken) {
       _beforeConstructor(_routerContract, _proposalImplementation, _votingToken);
       s_SuperAdmin = msg.sender;

       s_UpgradeAdmin = msg.sender;
       s_ProposalImplementation = _proposalImplementation;
       s_RouterContract = _routerContract;
       s_VotingToken = _votingToken;
   }

   /////////////////////////////////////////
   // Public Functions                    //
   /////////////////////////////////////////

   /**
    * @notice Creates a XaoDaoProposal proxy contract and returns its address.
    * @notice Returns the address even if the contract is already deployed.
    * @param salt - Unique salt for deterministic address generation.
    * @param quorumNeeded - The quorum needed for the proposal
    * @param details - The initialize details for the proposal
    * @return ret The deployed XaoDaoProposal proxy.
    */
   function createProposalProxy(
       uint256 salt,
       uint256 quorumNeeded,
       XaoDaoProposal.ProposalDetails memory details
   ) public onlyAdmin returns (XaoDaoProposal ret) {
       address addr = getProposalProxyAddress(salt, quorumNeeded, details);
       uint codeSize = addr.code.length;
       if (codeSize > 0) {
           return XaoDaoProposal(payable(addr));
       }
       ret = XaoDaoProposal(payable(new ERC1967Proxy{salt: bytes32(salt)}(
           address(s_ProposalImplementation),
           abi.encodeCall(
               XaoDaoProposal.initialize,
               (s_VotingToken, s_RouterContract, quorumNeeded, details)
           )
       )));

       s_ProposalProxyAddress[details.proposalID] = address(ret);
       emit ProposalProxyAddressCreated(ret);
   }

   /**
    * @notice Calculates the counterfactual address of the XaoDaoProposal proxy contract.
    * @param salt Unique salt for deterministic address generation.
    * @param quorumNeeded - The quorum needed for the proposal
    * @param details - The initialize details for the proposal
    * @return The predicted proxy address.
    */
   function getProposalProxyAddress(
       uint256 salt,
       uint256 quorumNeeded,
       XaoDaoProposal.ProposalDetails memory details
   ) public view returns (address) {
       return Create2.computeAddress(bytes32(salt), keccak256(abi.encodePacked(
           type(ERC1967Proxy).creationCode,
           abi.encode(
               address(s_ProposalImplementation),
               abi.encodeCall(
                   XaoDaoProposal.initialize,
                   (s_VotingToken, s_RouterContract, quorumNeeded, details)
               )
           )
       )));
   }

   /**
    * @notice Updates the addresses for the contract variables.
    * @param _proposalImplementation New implementation contract address.
    * @param _routerContract New router contract address.
    * @param _votingToken New voting token contract address.
    */
   function updateBaseContracts(
       address _proposalImplementation,
       address _routerContract,
       address _votingToken
   ) public onlyAdmin {
       s_ProposalImplementation = _proposalImplementation;
       s_RouterContract = _routerContract;
       s_VotingToken = _votingToken;
   }

   /////////////////////////////////////////
   // Public & External View Functions    //
   /////////////////////////////////////////

   /**
    * @notice View the address of the proxy contract.
    * @param _proposalId The identifier of the proposal to view the proxy address.
    * @return proxyContractAddress The address of the proposal proxy contract.
    */
   function getProxyContractAddress(string memory _proposalId) public view returns (address proxyContractAddress) {
       return s_ProposalProxyAddress[_proposalId];
   }

   ///////////////////
   // Hooks         //
   ///////////////////

   /**
    * @notice Validates constructor inputs.
    * @param routerContract Address of the router contract.
    * @param _implementation Address of the implementation contract.
    * @param _votingToken Address of the voting token contract.
    */
   function _beforeConstructor(
       address routerContract,
       address _implementation,
       address _votingToken
   ) public pure {
       if (routerContract == address(0)) {
           revert ZeroAddress__CheckRouterContract();
       }
       if (_implementation == address(0)) {
           revert ZeroAddress__CheckImplementationContract();
       }
       if (_votingToken == address(0)) {
           revert ZeroAddress__CheckVotingTokenContract();
       }
   }
}


