/// <summary>Vertrag des Bau-Zwillings: Bauprozess und Skript für die zweite IDE.</summary>
unit Atlas.IDE.Build.Twin.Contract.Process;

interface

uses
  System.SysUtils,
  Atlas.IDE.Build.Twin.Contract;

type
  /// <summary>AtlasServer --build als Prozess; es läuft höchstens einer. Mit der letzten Referenz ist er vergessen,
  /// sein Ende meldet dann niemand mehr. Nur im Hauptthread.</summary>
  IAtlasTwinProcess = interface
    ['{E31C7A52-6F0D-4B98-A4C5-17D9B2608FE3}']
    /// <summary>Startet den Server mit AArguments im Ordner AFolder; das Ende kommt über ADone aus Poll. False mit
    /// AReason, wenn er nicht startet.</summary>
    function Run(const AFolder, AArguments: string; const ADone: TAtlasTwinDone; out AReason: string): Boolean;
    /// <summary>Gibt neuen Fortschritt an AProgress (alles, was der Server seit seinem Start gemeldet hat) und ruft
    /// nach dem Ende des Prozesses ADone aus Run. Nichts, solange keiner läuft.</summary>
    procedure Poll(const AProgress: TProc<string>);
    /// <summary>Beendet den Server samt MSBuild bzw. der Bau-IDE; das Ende meldet Poll. False mit der Meldung AMessage
    /// für den Benutzer, wenn er sich nicht beenden lässt; True auch, wenn keiner läuft.</summary>
    function Kill(out AMessage: string): Boolean;
  end;

  /// <summary>Sucht Build-Ide.ps1, das Skript für den Bau in einer zweiten IDE.</summary>
  IAtlasTwinScript = interface
    ['{0A6D94F8-3B27-4E51-9C80-5FD1E7B3A249}']
    /// <summary>Datei ASetting (build.twin.script), sonst Tools\Build-Ide.ps1 im Ordner von AProject oder darüber; '' =
    /// nicht gefunden.</summary>
    function Find(const ASetting, AProject: string): string;
  end;

implementation

end.
