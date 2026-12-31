/// <summary>Contract des Framework-Features JsonRpc: Befehle eines Servers und ihre Anmeldung
/// (workspace/executeCommand, #28).</summary>
/// <remarks>
/// Ein Feature mit eigenen Befehlen setzt IServerCommandFeature in seiner Rolle Adapters um und meldet sie über
/// IServerCommandRegistrar an; die Befehlstabelle dahinter kennt nur die Komposition.</remarks>
unit Atlas.Common.JsonRpc.Contract.Commands;

interface

uses
  System.JSON,
  Atlas.Common.JsonRpc.Contract;

type
  /// <summary>Führt einen Befehl aus; AArguments darf nil sein. Ergebnis geht an den Aufrufer.</summary>
  TServerCommandHandler = reference to function(const AArguments: TJSONArray): TJSONValue;

  /// <summary>Wie TServerCommandHandler, mit dem Abbruchsignal der Anfrage (nil ohne Anfrage). Der Handler prüft es
  /// regelmäßig und löst über ThrowIfCancellationRequested RequestCancelled aus.</summary>
  TServerCancellableCommandHandler = reference to function(const AArguments: TJSONArray;
    const ACancellation: IJsonRpcCancellationToken): TJSONValue;

  /// <summary>Nimmt Befehle nach Namen entgegen. Ein schon gemeldeter Name bekommt den neuen Handler.</summary>
  /// <remarks>Gilt nur während IServerCommandFeature.RegisterCommands: Das Objekt dahinter zählt keine Referenzen,
  /// ein Feature behält es nicht.</remarks>
  IServerCommandRegistrar = interface
    ['{C35A7E91-48D6-4B20-A7F3-92E1D06B8C5F}']
    /// <summary>Befehl ohne Abbruchsignal; er läuft in der Reihenfolge der Nachrichten.</summary>
    procedure Register(const ACommand: string; const AHandler: TServerCommandHandler);
    /// <summary>Wie Register für einen threadsicheren Befehl, der nur liest; er läuft nebenläufig (#874).</summary>
    procedure RegisterConcurrent(const ACommand: string; const AHandler: TServerCommandHandler);
    /// <summary>Wie Register; der Handler bekommt das Abbruchsignal der Anfrage.</summary>
    procedure RegisterCancellable(const ACommand: string; const AHandler: TServerCancellableCommandHandler);
    /// <summary>Wie RegisterConcurrent; der Handler bekommt das Abbruchsignal der Anfrage.</summary>
    procedure RegisterConcurrentCancellable(const ACommand: string;
      const AHandler: TServerCancellableCommandHandler);
  end;

  /// <summary>Befehlsseite eines Features: führt eigene Befehle aus.</summary>
  /// <remarks>Die Handler verweisen auf das Feature, ohne es zu halten: Die Komposition hält es, solange Befehle
  /// laufen können.</remarks>
  IServerCommandFeature = interface
    ['{0B8F62D7-E3A4-4F59-8D1C-7A5E94C2B036}']
    /// <summary>Meldet die Befehle des Features bei ARegistrar an.</summary>
    procedure RegisterCommands(const ARegistrar: IServerCommandRegistrar);
  end;

implementation

end.
