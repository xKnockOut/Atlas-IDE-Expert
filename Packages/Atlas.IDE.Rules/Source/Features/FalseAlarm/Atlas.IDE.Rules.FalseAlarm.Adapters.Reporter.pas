/// <summary>„Fehlalarm melden …“ im Modul Prüfregeln: Minimalfall vom Server holen und den Dialog zeigen.</summary>
/// <remarks>
/// „Fehlalarm melden …“ im Modul Prüfregeln (#2604): im Kontextmenü von „Atlas-Prüfung“ und im Befund-Hover, nur mit
/// problems.reportFalseAlarm. Base (Fenster und Hover) fragt laufende Module nach IAtlasFalseAlarmReporter.
/// Der Melder lässt den Server den Befund zu einem Minimalfall verkleinern (atlas.server.minimalCase, nebenläufig und
/// mit längerer Frist: Der Server prüft die Regel viele Male) und reicht den Fall dem Dialog. Der Server baut ihn aus
/// dem Text des Editors und schreibt nichts; gesendet wird erst, wenn der Nutzer im Dialog eine Schaltfläche drückt.
/// Server, Meldung, Dialog und Einstellungen reicht die Shell des Moduls als TAtlasFalseAlarmServices herein; die
/// Antwort erreicht das Modul nur, solange es angemeldet ist (Regel 3).</remarks>
unit Atlas.IDE.Rules.FalseAlarm.Adapters.Reporter;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.Rules,
  Atlas.IDE.Rules.FalseAlarm.Contract;

type
  /// <summary>Anfrage im Hintergrund an den laufenden Server; ADone läuft im Hauptthread und nur, solange der Scope
  /// des Moduls offen ist. False = nicht gestartet.</summary>
  TAtlasFalseAlarmAsk = reference to function(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal;
    const ADone: TProc<string>): Boolean;

  /// <summary>Was der Melder braucht; die Shell des Moduls setzt es.</summary>
  TAtlasFalseAlarmServices = record
    Ask: TAtlasFalseAlarmAsk;
    Message: TProc<string>;
    Show: TAtlasFalseAlarmShow;
    /// <summary>Texte zum Fall für den Dialog.</summary>
    Text: IAtlasFalseAlarmText;
    /// <summary>Datei des oberen Editors ('' ohne).</summary>
    TopFile: TFunc<string>;
    Version: TFunc<string>;
    /// <summary>Seite für neue Issues (immer eine Webadresse).</summary>
    ReportUrl: TFunc<string>;
    /// <summary>problems.reportFalseAlarm.</summary>
    Enabled: TFunc<Boolean>;
  end;

  TAtlasIdeFalseAlarm = class(TInterfacedObject, IAtlasFalseAlarmReporter)
  private
    FServices: TAtlasFalseAlarmServices;
  public
    /// <summary>Melder mit den Diensten AServices der IDE.</summary>
    constructor Create(const AServices: TAtlasFalseAlarmServices);
    destructor Destroy; override;
    /// <inheritdoc/>
    function CanReport: Boolean;
    /// <inheritdoc/>
    procedure Report(const APlace: TAtlasRuleFindingPlace);
  end;

implementation

uses
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Rules.FalseAlarm.Internals.Report,
  Atlas.IDE.Rules.FalseAlarm.Internals.Texts;

const
  /// <summary>Der Server prüft die Regel viele Male; das dauert länger als ein Befehl sonst.</summary>
  cCaseTimeoutMs = 180000;

/// <summary>Antwort des Servers als Fall; ASucceeded False ohne Antwort oder ohne lesbaren Fall.</summary>
function AnswerReader(const ADone: TAtlasFalseAlarmDone): TProc<string>;
var
  mDone: TAtlasFalseAlarmDone;
begin
  mDone := ADone;
  Result :=
    procedure(AAnswer: string)
    var
      mFound: TAtlasFalseAlarmCase;
    begin
      mFound := Default(TAtlasFalseAlarmCase);
      mDone(mFound, (AAnswer <> '') and TAtlasFalseAlarmReport.ParseAnswer(AAnswer, mFound));
    end;
end;

/// <summary>Fall zu Datei, Regel und Stelle beim Server anfragen; False = nicht gestartet.</summary>
function AskCase(const AServices: TAtlasFalseAlarmServices; const APlace: TAtlasRuleFindingPlace;
  const AFileName: string; ANeutralize: Boolean; const ADone: TAtlasFalseAlarmDone): Boolean;
begin
  Result := AServices.Ask(TAtlasFalseAlarmReport.cCommand,
    TAtlasFalseAlarmReport.ArgumentsJson(AFileName, APlace.Rule, APlace.StartLine, APlace.StartCharacter,
    ANeutralize), cCaseTimeoutMs, AnswerReader(ADone));
end;

/// <summary>Die Neuanfrage des Dialogs (Namen ersetzen an/aus) zum selben Befund; nicht gestartet meldet sie als
/// gescheitert.</summary>
function RebuildOf(const AServices: TAtlasFalseAlarmServices; const APlace: TAtlasRuleFindingPlace;
  const AFileName: string): TAtlasFalseAlarmRebuild;
var
  mServices: TAtlasFalseAlarmServices;
  mPlace: TAtlasRuleFindingPlace;
  mFileName: string;
begin
  mServices := AServices;
  mPlace := APlace;
  mFileName := AFileName;
  Result :=
    procedure(ANeutralize: Boolean; const ADone: TAtlasFalseAlarmDone)
    begin
      if not AskCase(mServices, mPlace, mFileName, ANeutralize, ADone) then
      begin
        ADone(Default(TAtlasFalseAlarmCase), False);
      end;
    end;
end;

/// <summary>Der Fall ist da (oder nicht): Dialog zeigen bzw. den Grund melden.</summary>
function CaseDone(const AServices: TAtlasFalseAlarmServices; const APlace: TAtlasRuleFindingPlace;
  const AFileName: string): TAtlasFalseAlarmDone;
var
  mServices: TAtlasFalseAlarmServices;
  mPlace: TAtlasRuleFindingPlace;
  mFileName: string;
begin
  mServices := AServices;
  mPlace := APlace;
  mFileName := AFileName;
  Result :=
    procedure(const AFound: TAtlasFalseAlarmCase; ASucceeded: Boolean)
    var
      mSession: TAtlasFalseAlarmSession;
    begin
      if not ASucceeded then
      begin
        mServices.Message(TAtlasRulesFalseAlarmStrings.Fmt(TAtlasRulesFalseAlarmTextId.MessageFailed,
          [mPlace.Rule, TAtlasRulesFalseAlarmStrings.Text(TAtlasRulesFalseAlarmTextId.MessageNoAnswer)]));
        Exit;
      end;
      mSession := Default(TAtlasFalseAlarmSession);
      mSession.Rule := mPlace.Rule;
      mSession.Version := mServices.Version();
      mSession.ReportUrl := mServices.ReportUrl();
      mSession.Found := AFound;
      mSession.Text := mServices.Text;
      mSession.NamesReplaced := True;
      mSession.Rebuild := RebuildOf(mServices, mPlace, mFileName);
      mServices.Show(mSession);
    end;
end;

{ TAtlasIdeFalseAlarm }

constructor TAtlasIdeFalseAlarm.Create(const AServices: TAtlasFalseAlarmServices);
begin
  inherited Create;
  FServices := AServices;
end;

destructor TAtlasIdeFalseAlarm.Destroy;
begin
  FServices := Default(TAtlasFalseAlarmServices);
  inherited Destroy;
end;

function TAtlasIdeFalseAlarm.CanReport: Boolean;
begin
  Result := Assigned(FServices.Enabled) and FServices.Enabled();
end;

procedure TAtlasIdeFalseAlarm.Report(const APlace: TAtlasRuleFindingPlace);
var
  mFileName: string;
begin
  if not CanReport then
  begin
    Exit;
  end;
  if APlace.Rule = '' then
  begin
    FServices.Message(TAtlasRulesFalseAlarmStrings.Text(TAtlasRulesFalseAlarmTextId.MessageNoRule));
    Exit;
  end;
  mFileName := APlace.FileName;
  if mFileName = '' then
  begin
    mFileName := FServices.TopFile();
  end;
  if mFileName = '' then
  begin
    FServices.Message(TAtlasRulesFalseAlarmStrings.Text(TAtlasRulesFalseAlarmTextId.MessageNoFile));
    Exit;
  end;
  FServices.Message(TAtlasRulesFalseAlarmStrings.Fmt(TAtlasRulesFalseAlarmTextId.MessageBuilding, [APlace.Rule]));
  if not AskCase(FServices, APlace, mFileName, True, CaseDone(FServices, APlace, mFileName)) then
  begin
    FServices.Message(TAtlasStrings.Text(TAtlasTextId.ProblemsNoServer));
  end;
end;

end.
