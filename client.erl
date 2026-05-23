-module(client).
-export([start/0, listen/0]).

-define(RESET, "\e[0m").
-define(VERT, "\e[32m").
-define(CYAN, "\e[36m").
-define(JAUNE, "\e[33m").
-define(ROUGE, "\e[31m").
-define(CLEAR, "\e[H\e[2J").

start() ->
    %% Nettoyage natif de l'ecran
    io:format("~s", [?CLEAR]),
    io:format("~s==========================================~n", [?JAUNE]),
    io:format("       📲 BIENVENUE SUR ERLANCHAT         ~n"),
    io:format("==========================================~s~n~n", [?RESET]),
    
    RawNode = io:get_line("Entrez le noeud du serveur (ex: serveur_chat@PCNIzar) : "),
    %% On nettoie les sauts de ligne ET les guillemets eventuels
    CleanNodeStr = string:trim(RawNode, both, "'\"\n\r "),
    ServerNode = list_to_atom(CleanNodeStr),
    
    RawName = io:get_line("Entrez votre pseudo : "),
    Username = string:trim(RawName, both, "\n\r "),
    
    io:format("~sConnexion au serveur...~s~n", [?CYAN, ?RESET]),
    
    ListenerPid = spawn(client, listen, []),
    {chat_server, ServerNode} ! {ListenerPid, login, Username},
    
    input_loop(ServerNode, Username).

input_loop(ServerNode, Username) ->
    Input = io:get_line(?VERT ++ Username ++ " > " ++ ?RESET),
    CleanMsg = string:trim(Input),
    
    case CleanMsg of
        "quit" -> 
            io:format("~sDeconnexion en cours...~s~n", [?ROUGE, ?RESET]),
            ok; %% Laisse le processus s'arreter
        "" -> 
            input_loop(ServerNode, Username);
        _ ->
            {chat_server, ServerNode} ! {send, Username, CleanMsg},
            input_loop(ServerNode, Username)
    end.

listen() ->
    receive
        {_ServerPid, ok, Msg} ->
            io:format("~n~s[SYSTEME] ~s~s~n", [?JAUNE, Msg, ?RESET]),
            listen();
        {broadcast, "SYSTEME", Msg} ->
            io:format("~n~s[SYSTEME] ~s~s~n", [?JAUNE, Msg, ?RESET]),
            listen();
        {broadcast, Sender, Msg} ->
            io:format("~n~s[~s]~s : ~s~n", [?CYAN, Sender, ?RESET, Msg]),
            listen()
    end.