/// <summary>Teile des Features Access für die Shell: Eingänge, Anzeige, Protokoll, IDE-Zustand und Kopplung.</summary>
/// <remarks>
/// Die Shell hält IAtlasAccessParts von der Anmeldung bis zum Abmelden des Moduls und legt darüber die Teile der
/// Feature-Tabelle an. Jeder Teil läuft, solange die Shell ihn hält; sie ruft Tick im Abstand TickMs auf und setzt ihn
/// zum Beenden auf nil (er räumt dann auf und antwortet, wo noch jemand wartet, Regel 3). Alle Teile teilen sich
/// Pause, Protokoll und Randmarken und müssen vor IAtlasAccessParts enden. Umgesetzt in
/// Atlas.IDE.Assistants.Access.Providers.Parts. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Assistants.Access.Contract.Parts;

interface

uses
  System.SysUtils,
  Atlas.Text.IdeContext.Contract,
  Atlas.Plugin.Build.Contract,
  Atlas.IDE.Base.Foundation.BuildRequests,
  Atlas.IDE.Base.Foundation.DebugControl,
  Atlas.IDE.Assistants.Access.Contract.DebugBar,
  Atlas.IDE.Assistants.Access.Contract.EditMarks,
  Atlas.IDE.Assistants.Access.Contract.Link,
  Atlas.IDE.Assistants.Access.Contract.Log,
  Atlas.IDE.Assistants.Access.Contract.Questions,
  Atlas.IDE.Assistants.Access.Contract.Services;

type
  /// <summary>Rechte aus den Einstellungen debug.mcp.sideEffects, debug.mcp.modify und debug.mcp.attach.</summary>
  TAtlasDebugRights = record
    SideEffects: Boolean;
    Modify: Boolean;
    Attach: Boolean;
    /// <summary>Rechte aus den drei Schaltern: Nebenwirkungen, Ändern von Werten, Anhängen an Prozesse.</summary>
    class function Make(ASideEffects, AModify, AAttach: Boolean): TAtlasDebugRights; static;
  end;

  /// <summary>Stand der IDE ohne Prozess und Build: Editor, Auswahl, Projekt, Reiter.</summary>
  TAtlasIdeContextRead = reference to function: TIdeContext;

  /// <summary>Laufender Teil mit eigenem Takt.</summary>
  IAtlasAccessPart = interface
    ['{B7623AAD-6CC0-425B-A66D-F8415B71CB27}']
    /// <summary>Takt der Shell alle TickMs.</summary>
    procedure Tick;
    /// <summary>Abstand der Takte in Millisekunden.</summary>
    function TickMs: Cardinal;
  end;

  /// <summary>Eingang für Builds von KI-Assistenten (#261).</summary>
  IAtlasAccessBuilds = interface(IAtlasAccessPart)
    ['{546B8EFA-9116-4442-AEEA-728EE20983AD}']
    /// <summary>Verwirft den laufenden Build: Er ruft danach nicht mehr zurück, und die Anzeige meldet sein Ende.
    /// </summary>
    procedure Forget;
  end;

  /// <summary>Eingang für Debug-Aufträge von KI-Assistenten (#1874).</summary>
  IAtlasAccessDebug = interface(IAtlasAccessPart)
    ['{37F5BEB1-186D-46B9-ACF1-77CE4F2B3AEC}']
    /// <summary>„Pause für KI“ (True) bzw. „Fortsetzen“ (False).</summary>
    procedure SetPaused(AValue: Boolean);
  end;

  /// <summary>Anzeige „KI-Assistent aktiv“ im Statusfeld (#1906).</summary>
  IAtlasAccessBanner = interface(IAtlasAccessPart)
    ['{73D48343-9C3F-4D8C-8AEB-F689BD79C14A}']
    /// <summary>Feld sofort nachführen (nach einem Auftrag).</summary>
    procedure Refresh;
  end;

  /// <summary>Zustand der IDE für get_ide_context (#2050).</summary>
  IAtlasAccessContext = interface(IAtlasAccessPart)
    ['{9FE2DACB-A17D-4FE0-A2EC-2F84C2BF9DD0}']
    /// <summary>Letzter Build der IDE (nicht die Hintergrundprüfung von Atlas).</summary>
    procedure BuildRemembered(const AMessages: TArray<TAtlasCompilerMessage>; const AProject: TAtlasCompileProject;
      const AVerdict: TAtlasBuildVerdict);
  end;

  /// <summary>Kopplung mit Kommandozeilen-Assistenten (#2377).</summary>
  IAtlasAccessLink = interface(IAtlasAccessPart)
    ['{067A212C-F475-40B7-AD39-226ED1DF51B0}']
    /// <summary>Einstellungen assistants.link.* übernehmen (gilt sofort bzw. ab dem nächsten tools/list).</summary>
    procedure ApplySettings;
    /// <summary>Datei und Zeilen der Auswahl an alle Verbindungen (at_mentioned).</summary>
    procedure Mention;
    /// <summary>Mindestens ein Assistent ist verbunden.</summary>
    function IsConnected: Boolean;
  end;

  /// <summary>Pause, Protokoll und Randmarken des Moduls und die Teile, die damit arbeiten.</summary>
  IAtlasAccessParts = interface
    ['{D8B2CE20-B121-4E04-AC37-C15A09713014}']
    /// <summary>Pause für KI-Assistenten: neue Aufträge werden abgelehnt (#1906).</summary>
    function Paused: Boolean;
    /// <summary>Pause für KI-Assistenten ein- bzw. ausschalten; den Debug-Eingang benachrichtigt die Shell.</summary>
    procedure SetPaused(AValue: Boolean);
    /// <summary>Protokoll ein- oder ausschalten (ausgeschaltet nimmt es nichts an und ist leer).</summary>
    procedure EnableLog(AEnabled: Boolean);
    /// <summary>Höchstzahl der Einträge im Protokoll (begrenzt); die ältesten darüber fallen weg.</summary>
    procedure LimitLog(AMaxEntries: Integer);
    /// <summary>Randmarken an Zeilen, die ein KI-Assistent geändert hat (#2616).</summary>
    function Marks: IAtlasEditMarks;
    /// <summary>Protokoll für das Fenster „Atlas-KI-Protokoll“ (#2049). ARevertName: Name des Rückgängig-Schritts;
    /// ARevertDone: Meldung nach dem Zurücknehmen mit %s für den Dateinamen.</summary>
    function LogAccess(const AServices: TAtlasAccessServices; const ARevertName, ARevertDone: string):
      IAtlasAssistantsLogAccess;
    /// <summary>Eingang für Builds; ARequests liefert die Builds des Moduls Build-Pipeline (nil ohne Modul).
    /// </summary>
    function NewBuilds(const ARequests: TFunc<IAtlasBuildRequests>; const AServices: TAtlasAccessServices):
      IAtlasAccessBuilds;
    /// <summary>Eingang für Änderungen an offenen Dateien (#397); AOnEdited nach jeder angewendeten Änderung, auch
    /// einer zurückgehaltenen nach „Speichern und übernehmen“.</summary>
    function NewEdits(const AServices: TAtlasAccessServices; const AOnEdited: TAtlasEditedProc): IAtlasAccessPart;
    /// <summary>Eingang für Rückfragen (#2620); ANewView legt das Fenster an, AStatusItem setzt das Statusfeld.
    /// </summary>
    function NewQuestions(const ANewView: TAtlasQuestionViewFactory; const AStatusItem: TAtlasAccessStatusItem):
      IAtlasAccessPart;
    /// <summary>Anzeige im Statusfeld; AOnToggle schaltet die Pause um (Klick), AOnLog öffnet das KI-Protokoll
    /// (Rechtsklick).</summary>
    function NewBanner(const AOnToggle, AOnLog: TProc; const AStatusItem: TAtlasAccessStatusItem):
      IAtlasAccessBanner;
    /// <summary>IDE-Zustand; ARead liest Editor, Auswahl, Projekt und Reiter.</summary>
    function NewContext(const ARead: TAtlasIdeContextRead): IAtlasAccessContext;
    /// <summary>Kopplung; AHost: Editor, Vergleichsfenster und Menü.</summary>
    function NewLink(const AServices: TAtlasAccessServices; const AHost: TAtlasLinkHost): IAtlasAccessLink;
    /// <summary>Eingang für Debug-Aufträge: AControl liefert den Debugger (nil ohne Modul), ARights die Rechte aus den
    /// Einstellungen; AOnChange nach jeder Änderung von Pause, Sitzung oder Zähler; AOnMessage: Zeile für die
    /// Meldungsansicht. ABar: Quelle der Leiste „KI-Assistent debuggt“; sie hält den Eingang, die Leiste muss
    /// also vor ihm gehen.</summary>
    function NewDebug(const AControl: TFunc<IAtlasDebugControl>; const ARights: TFunc<TAtlasDebugRights>;
      const AOnChange: TProc; const AOnMessage: TProc<string>; out ABar: IAtlasDebugBarSource): IAtlasAccessDebug;
  end;

implementation

{ TAtlasDebugRights }

class function TAtlasDebugRights.Make(ASideEffects, AModify, AAttach: Boolean): TAtlasDebugRights;
begin
  Result.SideEffects := ASideEffects;
  Result.Modify := AModify;
  Result.Attach := AAttach;
end;

end.
