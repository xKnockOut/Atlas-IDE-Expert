/// <summary>Was die Steuerung des Trackers von der IDE braucht (Takt, Vordergrund, Debugger, Kontextmenü,
/// Commit-Nachricht).</summary>
/// <remarks>
/// Was die Steuerung des Trackers von der IDE braucht, ohne VCL und Open Tools API: Takt, ob die IDE vorn ist,
/// laufender Debugger-Prozess, ein Kontextmenü an einem Punkt und das Nachrichtenfeld des Commit-Dialogs. In der IDE
/// liefert es das Hosting (Atlas.IDE.Tracker.Issues.Hosting.Host), ohne IDE ist es still.</remarks>
unit Atlas.IDE.Tracker.Issues.Contract.Host;

interface

uses
  System.SysUtils,
  System.Types;

type
  /// <summary>Eintrag eines Kontextmenüs: Text ('-' = Trennlinie) und Klick (nil = nur Anzeige, gesperrt).
  /// </summary>
  TAtlasTrackerMenuEntry = record
    Caption: string;
    OnClick: TProc;
    /// <summary>Eintrag mit Text ACaption und Klick AOnClick.</summary>
    class function Make(const ACaption: string; const AOnClick: TProc): TAtlasTrackerMenuEntry; static;
    /// <summary>Trennlinie.</summary>
    class function Line: TAtlasTrackerMenuEntry; static;
    /// <summary>Ist der Eintrag eine Trennlinie?</summary>
    function IsLine: Boolean;
  end;

  TAtlasTrackerMenuEntries = TArray<TAtlasTrackerMenuEntry>;

  IAtlasTrackerHost = interface
    ['{C7D2A915-3E48-4B6F-9A02-58E1F4B7C3D6}']
    /// <summary>Ruft AOnTick alle AIntervalMs im Hauptthread, bis das Ergebnis freigegeben ist; nil ohne Takt.
    /// </summary>
    function StartTicker(AIntervalMs: Integer; const AOnTick: TProc): IInterface;
    /// <summary>Die IDE ist die aktive Anwendung (Eingaben zählen nur dann).</summary>
    function AppActive: Boolean;
    /// <summary>Der Debugger hat einen laufenden Prozess.</summary>
    function DebuggerRunning: Boolean;
    /// <summary>Kontextmenü mit AEntries an APoint (Bildschirm); nichts ohne Einträge.</summary>
    procedure PopupMenu(const AEntries: TAtlasTrackerMenuEntries; const APoint: TPoint);
    /// <summary>Ist ein Commit-Dialog der IDE vorn, bekommt sein Nachrichtenfeld einmal je Dialog den Text
    /// AEdit(bisheriger Text); was der Benutzer danach ändert, bleibt. True, wenn sich der Text geändert hat.
    /// </summary>
    function EditCommitMessage(const AEdit: TFunc<string, string>): Boolean;
  end;

implementation

const
  cLineCaption = '-';

{ TAtlasTrackerMenuEntry }

class function TAtlasTrackerMenuEntry.Make(const ACaption: string; const AOnClick: TProc): TAtlasTrackerMenuEntry;
begin
  Result := Default(TAtlasTrackerMenuEntry);
  Result.Caption := ACaption;
  Result.OnClick := AOnClick;
end;

class function TAtlasTrackerMenuEntry.Line: TAtlasTrackerMenuEntry;
begin
  Result := Make(cLineCaption, nil);
end;

function TAtlasTrackerMenuEntry.IsLine: Boolean;
begin
  Result := Caption = cLineCaption;
end;

end.
