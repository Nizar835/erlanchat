-module(server).
-export([start/0, loop/1]).

%% Definition de la table Mnesia
-record(message, {id, sender, text}).

start() ->
    %% Initialisation propre de Mnesia
    mnesia:create_schema([node()]),
    mnesia:start(),
    mnesia:create_table(message, [{attributes, record_info(fields, message)}]),
    
    Pid = spawn(server, loop, [[]]),
    register(chat_server, Pid),
    
    io:format("~n==========================================~n"),
    io:format("[OK] Serveur ErlanChat demarre !~n"),
    io:format(">> Ton NOEUD SERVEUR a copier est : ~p~n", [node()]),
    io:format("==========================================~n~n").

loop(Clients) ->
    receive
        {FromPid, login, Username} ->
            io:format(">>> Nouvel utilisateur connecte : ~s~n", [Username]),
            
            %% Le serveur surveille le processus client
            erlang:monitor(process, FromPid),
            
            FromPid ! {self(), ok, "Bienvenue sur ErlanChat !"},
            
            %% Recuperation et envoi de l'historique Mnesia
            FetchHistory = fun() -> mnesia:match_object({message, '_', '_', '_'}) end,
            {atomic, History} = mnesia:transaction(FetchHistory),
            SortedHistory = lists:keysort(2, History),
            lists:foreach(fun({message, _Id, OldSender, OldMsg}) ->
                FromPid ! {broadcast, OldSender, OldMsg}
            end, SortedHistory),
            
            %% Alerte generale d'arrivee
            broadcast(Clients, "SYSTEME", Username ++ " a rejoint le chat."),
            
            NewClients = [{Username, FromPid} | Clients],
            loop(NewClients);

        {send, SenderName, Msg} ->
            io:format(">>> ~s dit : ~s~n", [SenderName, Msg]),
            
            %% Sauvegarde Mnesia
            MsgId = erlang:unique_integer([positive, monotonic]), 
            WriteContext = fun() -> 
                mnesia:write(#message{id=MsgId, sender=SenderName, text=Msg}) 
            end,
            mnesia:transaction(WriteContext),

            broadcast(Clients, SenderName, Msg),
            loop(Clients);

        %% Capture de la deconnexion d'un client
        {'DOWN', _Ref, process, Pid, _Reason} ->
            case lists:keytake(Pid, 2, Clients) of
                {value, {Username, _}, RestClients} ->
                    io:format("<<< Utilisateur deconnecte : ~s~n", [Username]),
                    broadcast(RestClients, "SYSTEME", Username ++ " a quitte le chat."),
                    loop(RestClients);
                false ->
                    loop(Clients)
            end;

        Unknown ->
            io:format("[WARNING] Message inconnu : ~p~n", [Unknown]),
            loop(Clients)
    end.

broadcast([], _Sender, _Msg) ->
    ok;
broadcast([{_Name, Pid} | Rest], Sender, Msg) ->
    Pid ! {broadcast, Sender, Msg},
    broadcast(Rest, Sender, Msg).