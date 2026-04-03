// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

// Интерфейс токена (для получения баланса голосов)
interface IToken {
    function balanceOf(address account) external view returns (uint256);
}

// Интерфейс конфигурационного контракта (динамические параметры)
interface IConfig {
    function proposalThreshold() external view returns (uint256);
    function quorum() external view returns (uint256);
    function votingDuration() external view returns (uint256);
}

// ==========================================================
// GOVERNANCE (версия с внешним Config контрактом)
// ==========================================================

contract Governance {

    // Структура предложения
    struct Proposal {
        string description;      // описание предложения
        uint256 forVotes;        // голоса "за"
        uint256 againstVotes;    // голоса "против"
        uint256 startTime;       // время начала голосования
        uint256 endTime;         // время окончания голосования
        bool executed;           // выполнено ли предложение
    }

    // Токен голосования
    IToken public immutable token;

    // Контракт конфигурации (где хранятся параметры)
    IConfig public config;

    // Счетчик предложений
    uint256 public proposalCount;

    // Хранилище предложений
    mapping(uint256 => Proposal) private proposals;

    // Проверка: голосовал ли пользователь
    mapping(uint256 => mapping(address => bool)) public hasVoted;

    // ================= EVENTS =================

    // Создание предложения
    event ProposalCreated(
        uint256 indexed proposalId,
        address indexed proposer,
        string description,
        uint256 startTime,
        uint256 endTime
    );

    // Голосование
    event Voted(
        uint256 indexed proposalId,
        address indexed voter,
        bool support,
        uint256 weight
    );

    // Выполнение предложения
    event ProposalExecuted(
        uint256 indexed proposalId,
        uint256 forVotes,
        uint256 againstVotes
    );

    // ================= CONSTRUCTOR =================

    constructor(address tokenAddress, address configAddress) {

        // Проверка адресов
        require(tokenAddress != address(0), "ZERO_TOKEN");
        require(configAddress != address(0), "ZERO_CONFIG");

        // Инициализация
        token = IToken(tokenAddress);
        config = IConfig(configAddress);
    }

    // ================= CREATE PROPOSAL =================

    function createProposal(string calldata description) external returns (uint256 proposalId) {

        // Проверка: описание не пустое
        require(bytes(description).length > 0, "EMPTY_DESCRIPTION");

        // Получаем threshold из config
        uint256 threshold = config.proposalThreshold();

        // Проверка: достаточно токенов для создания
        require(token.balanceOf(msg.sender) >= threshold, "INSUFFICIENT_POWER");

        // Создаем ID
        proposalId = proposalCount;
        proposalCount++;

        // Получаем ссылку на proposal
        Proposal storage p = proposals[proposalId];

        // Заполняем данные
        p.description = description;

        // Время начала
        p.startTime = block.timestamp;

        // Получаем длительность из config
        uint256 duration = config.votingDuration();

        // Время окончания
        p.endTime = block.timestamp + duration;

        // Логируем событие
        emit ProposalCreated(proposalId, msg.sender, description, p.startTime, p.endTime);
    }

    // ================= VOTE =================

    function vote(uint256 proposalId, bool support) external {

        // Получаем proposal
        Proposal storage p = _getProposal(proposalId);

        // Проверка: голосование началось
        require(block.timestamp >= p.startTime, "NOT_STARTED");

        // Проверка: не закончилось
        require(block.timestamp < p.endTime, "ENDED");

        // Проверка: еще не голосовал
        require(!hasVoted[proposalId][msg.sender], "ALREADY_VOTED");

        // Вес голоса = баланс токена
        uint256 weight = token.balanceOf(msg.sender);

        // Должен быть > 0
        require(weight > 0, "NO_POWER");

        // Отмечаем голосование
        hasVoted[proposalId][msg.sender] = true;

        // Учитываем голос
        if (support) {
            p.forVotes += weight;
        } else {
            p.againstVotes += weight;
        }

        // Логируем событие
        emit Voted(proposalId, msg.sender, support, weight);
    }

    // ================= EXECUTE =================

    function executeProposal(uint256 proposalId) external {

        // Получаем proposal
        Proposal storage p = _getProposal(proposalId);

        // Проверка: голосование завершено
        require(block.timestamp >= p.endTime, "NOT_FINISHED");

        // Проверка: не выполнено ранее
        require(!p.executed, "ALREADY_EXECUTED");

        // Общее количество голосов
        uint256 totalVotes = p.forVotes + p.againstVotes;

        // Получаем quorum из config
        uint256 minQuorum = config.quorum();

        // Проверка quorum
        require(totalVotes >= minQuorum, "QUORUM_FAIL");

        // Проверка результата
        require(p.forVotes > p.againstVotes, "REJECTED");

        // Отмечаем как выполненное
        p.executed = true;

        // Логируем выполнение
        emit ProposalExecuted(proposalId, p.forVotes, p.againstVotes);
    }

    // ================= VIEW =================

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
        Proposal storage p = _getProposal(proposalId);

        // Возвращаем данные
        return (p.description, p.forVotes, p.againstVotes, p.startTime, p.endTime, p.executed);
    }

    function proposalPassed(uint256 proposalId) external view returns (bool) {

        Proposal storage p = _getProposal(proposalId);

        // Если еще идет голосование — false
        if (block.timestamp < p.endTime) {
            return false;
        }

        // Общее количество голосов
        uint256 totalVotes = p.forVotes + p.againstVotes;

        // Получаем quorum
        uint256 minQuorum = config.quorum();

        // Проверка прохождения
        return totalVotes >= minQuorum && p.forVotes > p.againstVotes;
    }

    // ================= INTERNAL =================

    function _getProposal(uint256 proposalId) internal view returns (Proposal storage p) {

        // Проверка: существует ли proposal
        require(proposalId < proposalCount, "NOT_FOUND");

        // Возвращаем ссылку
        p = proposals[proposalId];
    }
}