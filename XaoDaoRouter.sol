// SPDX-License-Identifier: GPL-3.0
pragma solidity ^0.8.20;


import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "@openzeppelin/contracts/metatx/ERC2771Context.sol";
import {Admin} from "./Admin.sol";
import {XaoDaoProposal} from "./XaoDaoProposal.sol";
import {ProposalFactory} from "./ProposalFactory.sol";
import {XrpGovernance} from "./XrpGovernance.sol";

/**
* @title XaoDaoRouter
* @author Alisha M. Rajan
* @author Sindric Solutions
* @notice Router contract for interacting with XaoDaoProposal, ProposalFactory, and XrpGovernance contracts
*/
contract XaoDaoRouter is Admin, ERC2771Context{
   //////////////////////
   // Errors           //
   //////////////////////
   /**
    * @notice Thrown when a zero address is provided for the governance token
    */
   error ZeroAddress__CheckTokenAddress();
   /**
    * @notice Thrown when a zero address is provided for the treasury
    */
   error ZeroAddress__CheckTreasuryAddress();
   /**
    * @notice Thrown when a zero address is provided for the proposal factory
    */
   error ZeroAddress__CheckFactoryAddress();
   /**
    * @notice Thrown when a zero address is provided for a proposal contract
    */
   error ZeroAddress__CheckProposalAddress();
   /**
    * @notice Thrown when a proposal is not initialized
    */
   error ProposalNotInitialized__CheckProposalId();
   /**
    * @notice Thrown when proposal details are invalid
    */
   error InvalidProposalDetails__CheckInputs();
   /**
    * @notice Thrown when an unsupported currency is provided
    */
   error CurrencyNotSupported__CheckCurrency();

   //////////////////////
   // Events //
   //////////////////////
   /**
    * @notice Emitted when a new proposal is created
    */
   event ProposalCreated(address indexed proposalContract, string indexed proposalId, address proposer);
   /**
    * @notice Emitted when a vote is cast on a proposal
    */
   event VoteCast(address indexed voter, address indexed proposalAddress, XaoDaoProposal.VoteType vote, uint256 weight);
   /**
    * @notice Emitted when a proposal is executed
    */
   event ProposalExecuted(address indexed proposalContract, address executor);

   //////////////////////
   // State Variables //
   //////////////////////

   address public immutable i_GovernanceToken;
   address public immutable i_ProposalFactory;

   //////////////////////
   // Constructor //
   //////////////////////
   /**
    * @notice Initializes the router with critical contract addresses
    * @param _governanceToken Address of the IVotes-compatible governance token
    * @param _proposalFactory Address of the ProposalFactory contract
    */
   constructor(address _governanceToken, address _proposalFactory, address trustedForwarder) ERC2771Context(trustedForwarder) {
       s_SuperAdmin = msg.sender;
     
       if (_governanceToken == address(0)) {
           revert ZeroAddress__CheckTokenAddress();
       }
       if (_proposalFactory == address(0)) {
           revert ZeroAddress__CheckFactoryAddress();
       }
       i_GovernanceToken = _governanceToken;
       i_ProposalFactory = _proposalFactory;
   }

   //////////////////////
   // Public Functions //
   //////////////////////
   /**
    * @notice Creates a new proposal via the ProposalFactory
    * @param salt Unique salt for deterministic address generation
    * @param quorumNeeded - The quorum needed for the proposal
    * @param details - The initialize details for the proposal
    * @return proposalAddress Address of the created proposal proxy
    */
   function createProposal(
       uint256 salt,
       uint256 quorumNeeded,
       XaoDaoProposal.ProposalDetails memory details
   ) public onlyAdmin returns (address) {
       _beforeCreateProposal(i_GovernanceToken, details);
       XaoDaoProposal proposal = ProposalFactory(i_ProposalFactory).createProposalProxy(
           salt, quorumNeeded, details
       );
       emit ProposalCreated(address(proposal), details.proposalID, details.proposer);
       return address(proposal);
   }

   /**
    * @notice Casts a vote on a proposal
    * @param proposalAddress - Address of the XaoDaoProposal contract
    * @param vote - Vote type (0 = For, 1 = Against, 2 = Abstain)
    */
   function castVote(address proposalAddress, XaoDaoProposal.VoteType vote) public {
       _checkProposalAddress(proposalAddress);
       address sender = _msgSender();
       XaoDaoProposal.ProposalDetails memory proposal = viewProposalDetails(proposalAddress);
       uint256 amount = getProposalWeight(sender, proposal.proposalID);
 
       bool success = XaoDaoProposal(proposalAddress).castVote(sender, vote, amount);

       if(success){
           XrpGovernance(i_GovernanceToken).burnFrom(sender, amount);
           emit VoteCast(sender, proposalAddress, vote, amount);
       }
   }

   /**
    * @notice Executes a proposal
    * @param proposalAddress - Address of the XaoDaoProposal contract
    */
   function executeProposal(address proposalAddress, XaoDaoProposal.VoteType winningVote) public onlyAdmin {
       _checkProposalAddress(proposalAddress);
       bool success = XaoDaoProposal(proposalAddress).execute(winningVote);
     
       if(success){
           emit ProposalExecuted(proposalAddress, proposalAddress);  
       }
   }

   //////////////////////
   // View Functions //
   //////////////////////
   /**
    * @notice Returns the governance token balance of a user
    * @param user Address of the user
    * @return balance User's governance token balance
    */
   function getGovernanceTokenBalance(address user) public view returns (uint256 balance) {
       return IERC20(i_GovernanceToken).balanceOf(user);
   }

   /**
    * @notice Returns the proposal weight of the user for a particular proposal
    * @param user -  Address of the user
    * @param proposalId - The Id of the proposal
    * @return weight - User's proposal weight
    */
   function getProposalWeight(address user, string memory proposalId) public view returns (uint256 weight) {
       return XrpGovernance(i_GovernanceToken).getProposalWeight(user, proposalId);
   }

   /**
    * @notice Returns the proposal details for a given proposal contract
    * @param proposalAddress - Address of the XaoDaoProposal contract
    * @return proposalDetails - The proposal details
    */
   function viewProposalDetails(address proposalAddress) public view returns (XaoDaoProposal.ProposalDetails memory proposalDetails) {
       _checkProposalAddress(proposalAddress);
       return XaoDaoProposal(proposalAddress).viewProposalDetails();
   }

   /**
    * @notice Returns the voting details for a given proposal contract
    * @param proposalAddress - Address of the XaoDaoProposal contract
    * @return votingDetails - The voting details
   */
   function viewVotingDetails(address proposalAddress) public view returns (XaoDaoProposal.VotingDetails memory votingDetails) {
       _checkProposalAddress(proposalAddress);
       return XaoDaoProposal(proposalAddress).viewVotingDetails();
   }

   /**
    * @notice Returns the voting details for a given proposal contract
    * @param proposalAddress - Address of the XaoDaoProposal contract
    * @return votingDetails - The voting details
    */
   function viewVotingDetailsAdmin(address proposalAddress) public view onlyAdmin returns (XaoDaoProposal.VotingDetails memory votingDetails) {
        _checkProposalAddress(proposalAddress);
        return XaoDaoProposal(proposalAddress).viewVotingDetailsAdmin();
   }

   /**
   * @notice Returns the quorum set in the proposal contract
   * @param proposalAddress - Address of the XaoDaoProposal contract
   */
   function viewQuorum(address proposalAddress) public view returns (uint256 quorum) {
       _checkProposalAddress(proposalAddress);
       return XaoDaoProposal(proposalAddress).viewQuorum();
   }

   /**
   * @notice Returns the total current votes voted in the proposal contract
   * @param proposalAddress - Address of the XaoDaoProposal contract
   */
   function viewTotalCurrentVotes(address proposalAddress) public view returns(uint256 totalVotes){
       _checkProposalAddress(proposalAddress);
       return XaoDaoProposal(proposalAddress).viewTotalCurrentVotes();
   }

   /**
   * @notice Returns the voting period set in the proposal contract
   * @param proposalAddress - Address of the XaoDaoProposal contract
   */
   function viewVotingPeriod(address proposalAddress) public view returns (uint256 votingPeriod){
       _checkProposalAddress(proposalAddress);
       return XaoDaoProposal(proposalAddress).viewVotingPeriod();
   }

   /**
   * @notice Returns the amount of votes votes by the user in the proposal contract
   * @param proposalAddress - Address of the XaoDaoProposal contract
   * @param user - Address of the user
   */
   function viewUserVotes(address proposalAddress, address user) public view returns (bool hasVoted, uint256 userVotes) {
       _checkProposalAddress(proposalAddress);
       return XaoDaoProposal(proposalAddress).viewUserVotes(user);
   }

   /**
   * @notice Returns a boolean to check if the quorum is reached in the proposal contract
   * @param proposalAddress - Address of the XaoDaoProposal contract
   */
   function viewQuorumReached(address proposalAddress) public view returns (bool quorumReached){
       _checkProposalAddress(proposalAddress);
       return XaoDaoProposal(proposalAddress).viewQuorumReached();
   }

   /**
   * @notice Returns the winning vote of the proposal contract
   * @param proposalAddress - Address of the XaoDaoProposal contract
   */
   function viewWinningVote(address proposalAddress) public view returns (bool winningVoteSet, XaoDaoProposal.VoteType winningVote){
       _checkProposalAddress(proposalAddress);
       return XaoDaoProposal(proposalAddress).viewWinningVote();
   }

   /**
    * @notice Returns the address of a proposal proxy by its ID
    * @param proposalId The proposal ID
    * @return proxyAddress The address of the proposal proxy
    */
   function getProxyContractAddress(string memory proposalId) public view returns (address proxyAddress) {
       return ProposalFactory(i_ProposalFactory).getProxyContractAddress(proposalId);
   }

   //////////////////////
   // Internal Functions //
   //////////////////////
   /**
    * @notice Validates proposal creation inputs
    * @param token - Governance token address
    * @param details - Proposal details
    */
   function _beforeCreateProposal(
       address token,
       XaoDaoProposal.ProposalDetails memory details
   ) internal pure {
       if (token == address(0)) {
           revert ZeroAddress__CheckTokenAddress();
       }
       if (details.proposer == address(0)) {
           revert InvalidProposalDetails__CheckInputs();
       }
       if (bytes(details.proposalID).length == 0) {
           revert InvalidProposalDetails__CheckInputs();
       }
   }

   /**
    * @notice Validates proposal contract address
    * @param proposalAddress Address to check
    */
   function _checkProposalAddress(address proposalAddress) public pure {
       if (proposalAddress == address(0)) {
           revert ZeroAddress__CheckProposalAddress();
       }
   }

}


