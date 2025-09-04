// SPDX-License-Identifier: MIT
// Compatible with OpenZeppelin Contracts ^5.0.0
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "@openzeppelin/contracts/token/ERC20/extensions/ERC20Burnable.sol";
import {Admin} from "./Admin.sol";
   

/**
* @title XrpGovernance
* @author Alisha M. Rajan
* @author Sindric Solutions
* @notice XrpGovernance contract to mint and burn governance tokens for XaoDao, transfer of tokens is disabled
*/

contract XrpGovernance is
   ERC20,
   ERC20Burnable,
   Admin
{

   //////////////////////
   // Events //
   //////////////////////
   /**
    * @notice Emitted when tokens are minted to a user
    */
   event TokenMinted(string indexed proposalId, address user, uint256 amount);

    /**
    * @notice Emitted when tokens are burned from a user
    */
   event TokenBurnt(address user, uint256 amount);

   //////////////////////
   // State Variables //
   //////////////////////
   mapping(address walletAdress => mapping(string proposalId => uint256 weight)) public s_ProposalWeight;

   //////////////////////
   // Constructor      //
   //////////////////////
   constructor()
       ERC20("XDao", "XDT")
   {
       s_IsAdmin[msg.sender] = true;
       s_SuperAdmin = msg.sender;
   }


   /////////////////////////////////////////
   // Public Functions                    //
   /////////////////////////////////////////

   /** @notice Mints a certain amount of tokens to an account
    * @param to - The address of the account the tokens are minted to
    * @param amount - The amount of tokens minted to the account
    * @param proposalID - The proposal ID for the proposal weight mapping
    */
   function mint(address to, uint256 amount, string memory proposalID) public onlyAdmin{
       s_ProposalWeight[to][proposalID] = amount;
       _mint(to, amount);

       emit TokenMinted(proposalID, to, amount);
   }

   /**
    * @notice Burns a certain amount of tokens from an account
    * @param account - The address of the account the tokens are burnt from
    * @param value - The amount of tokens burnt from the account
    */
   function burnFrom(address account, uint256 value) public override onlyAdmin{
       _burn(account, value);

        emit TokenBurnt(account, value);
   }


   /////////////////////////////////////////
   // Public View Functions               //
   /////////////////////////////////////////

   /**
    * @notice Gets the proposal weight of a user for a specific proposal
    * @param user - The address of the user
    * @param proposalID - The proposal ID for the proposal weight mapping
    * @return weight - The proposal weight of the user for the specific proposal
    */
   function getProposalWeight(address user, string memory proposalID) public view returns(uint256 weight){
       return s_ProposalWeight[user][proposalID];
   }
}


