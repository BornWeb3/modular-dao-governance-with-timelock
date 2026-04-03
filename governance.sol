// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

// Интерфейс токена, откуда будем брать баланс пользователей (их "вес" голоса)
interface Token {
    function balanceOf(address account) external view returns (uint256);
}

// ==========================================================
// GOVERNANCE КОНТРАКТ (система голосования)
// ==========================================================

contract Governance {

    // Структура предложения (proposal)
    struct Proposal {
        string description;      // описание предложения
        uint256 forVotes;        // голоса "за"
        uint256 againstVotes;    // голоса "против"
        uint256 startTime;       // время начала голосования
        uint256 endTime;         // время окончания голосования
        bool executed;           // было ли предложение выполнено
    }

    // Адрес токена (через интерфейс)
    Token public immutable token;
    
    // Минимум токенов для создания предложения
    uint256 public immutable proposalThreshold;

    // Минимальное количество голосов для валидности (quorum)
    uint256 public immutable quorum;

    // Длительность голосования (в секундах)
    uint256 public immutable votingDuration;

    // Счетчик предложений
    uint256 public proposalCount;

    // Хранилище всех предложений (proposalId => Proposal)
    mapping(uint256 => Proposal) private proposals;

    // Проверка: голосовал ли уже адрес по конкретному proposal
    mapping(uint256 => mapping(address => bool)) public hasVoted;

    // ================= EVENTS =================

    // Событие создания предложения
    event ProposalCreated(
        uint256 indexed proposalId,
        address indexed proposer,
        string description,
        uint256 startTime,
        uint256 endTime
    );

    // Событие голосования
    event Voted(
        uint256 indexed proposalId,
        address indexed voter,
        bool support,     // true = "за", false = "против"
        uint256 weight    // вес голоса
    );

    // Событие выполнения предложения
    event ProposalExecuted(
        uint256 indexed proposalId,
        uint256 forVotes,
        uint256 againstVotes
    );

    // ================= CONSTRUCTOR =================

    constructor(
        address tokenAddress,
        uint256 creationThreshold,
        uint256 minQuorum,
        uint256 durationSeconds
    ) {
        // Проверка на нулевой адрес токена
        require(tokenAddress != address(0), "ZERO_TOKEN");

        // Длительность должна быть больше 0
        require(durationSeconds > 0, "ZERO_DURATION");

        // Инициализация
        token = Token(tokenAddress);
        proposalThreshold = creationThreshold;
        quorum = minQuorum;
        votingDuration = durationSeconds;
    }

    // ================= CREATE PROPOSAL =================

    function createProposal(string calldata description) external returns (uint256 proposalId) {

        // Проверка: описание не пустое
        require(bytes(description).length > 0, "EMPTY_DESCRIPTION");

        // Проверка: у отправителя достаточно токенов для создания proposal
        require(token.balanceOf(msg.sender) >= proposalThreshold, "INSUFFICIENT_POWER_TO_PROPOSE");

        // Присваиваем ID
        proposalId = proposalCount;
        proposalCount += 1;

        // Создаем proposal в storage
        Proposal storage p = proposals[proposalId];

        // Заполняем данные
        p.description = description;

        // Устанавливаем время начала и конца голосования
        p.startTime = block.timestamp;
        p.endTime = block.timestamp + votingDuration;

        // Логируем событие
        emit ProposalCreated(proposalId, msg.sender, description, p.startTime, p.endTime);
    }

    // ================= VOTE =================

    function vote(uint256 proposalId, bool support) external {

        // Получаем существующее предложение
        Proposal storage p = _getExistingProposal(proposalId);

        // Проверка: голосование началось
        require(block.timestamp >= p.startTime, "VOTING_NOT_STARTED");

        // Проверка: голосование еще не закончилось
        require(block.timestamp < p.endTime, "VOTING_ENDED");

        // Проверка: пользователь еще не голосовал
        require(!hasVoted[proposalId][msg.sender], "ALREADY_VOTED");

        // Получаем вес голоса = баланс токена
        uint256 weight = token.balanceOf(msg.sender);

        // Должен быть > 0
        require(weight > 0, "NO_VOTING_POWER");

        // Помечаем, что пользователь проголосовал
        hasVoted[proposalId][msg.sender] = true;

        // Добавляем голос
        if (support) {
            p.forVotes += weight;        // голос "за"
        } else {
            p.againstVotes += weight;   // голос "против"
        }

        // Логируем событие
        emit Voted(proposalId, msg.sender, support, weight);
    }

    // ================= EXECUTE =================

    function executeProposal(uint256 proposalId) external {

        // Получаем proposal
        Proposal storage p = _getExistingProposal(proposalId);

        // Проверка: голосование завершено
        require(block.timestamp >= p.endTime, "VOTING_NOT_FINISHED");

        // Проверка: еще не выполнено
        require(!p.executed, "PROPOSAL_ALREADY_EXECUTED");

        // Считаем общее количество голосов
        uint256 totalVotes = p.forVotes + p.againstVotes;

        // Проверка quorum (минимального участия)
        require(totalVotes >= quorum, "QUORUM_NOT_REACHED");

        // Проверка: голосов "за" больше, чем "против"
        require(p.forVotes > p.againstVotes, "PROPOSAL_REJECTED");

        // Отмечаем как выполненное
        p.executed = true;

        // Логируем выполнение
        emit ProposalExecuted(proposalId, p.forVotes, p.againstVotes);
    }

    // ================= VIEW FUNCTIONS =================

    function getProposal(uint256 proposalId)
        external
        view
        returns (
            string memory description,
            uint256 forVotes,
            uint256 againstVotes,
            uint256 startTime,
            uint256 endTime,
            bool executed
        )
    {
        // Получаем proposal
        Proposal storage p = _getExistingProposal(proposalId);

        // Возвращаем все данные
        return (p.description, p.forVotes, p.againstVotes, p.startTime, p.endTime, p.executed);
    }

    // Проверка: прошло ли предложение (без изменения состояния)
    function proposalPassed(uint256 proposalId) external view returns (bool) {

        Proposal storage p = _getExistingProposal(proposalId);

        // Если голосование еще идет — false
        if (block.timestamp < p.endTime) {
            return false;
        }

        // Считаем общее количество голосов
        uint256 totalVotes = p.forVotes + p.againstVotes;

        // Условие прохождения
        return totalVotes >= quorum && p.forVotes > p.againstVotes;
    }

    // ================= INTERNAL =================

    function _getExistingProposal(uint256 proposalId) internal view returns (Proposal storage p) {

        // Проверка: proposal существует
        require(proposalId < proposalCount, "PROPOSAL_NOT_FOUND");

        // Возвращаем ссылку на proposal
        p = proposals[proposalId];
    }
}