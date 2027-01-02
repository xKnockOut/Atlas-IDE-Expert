/// <summary>Befehle zu einem Block der Änderungsmarken: Zurücksetzen, Beiseitelegen, Stagen und nach Methoden
/// vergleichen.</summary>
/// <remarks>
/// Befehle zu einem Block der Änderungsmarken (#507, #898), für das Fenster „alter Stand“ und die Befehle am Cursor:
/// - Revert setzt den Block auf den Stand der Vergleichsbasis zurück, als ein Rückgängig-Schritt im Puffer (#397).
/// - Shelve hält ihn samt Umgebung fest und gibt ihn der Ablage „Beiseitegelegt“; sie setzt ihn über Revert zurück,
///   sobald er gespeichert ist. Ohne Ablage (editor.shelveHunks aus) gibt es den Befehl nicht.
/// - Stage nimmt den Block, so wie er im Editor steht, im Hintergrund in den Staging-Bereich auf (nur Git, nur
///   gegenüber der Arbeitskopie; editor.gitStageHunks).
/// - CompareUnit zeigt die ganze Unit gegen den letzten Commit im Fenster „Atlas-Vergleich“ (#2055), nur gegenüber der
///   Arbeitskopie, weil das Fenster keinen anderen Stand kennt; ohne vcs.structuredDiff gibt es den Befehl nicht.
/// Alles gilt nur, solange der Vergleich zum Text im Puffer passt. Nur im Hauptthread.</remarks>
unit Atlas.IDE.VersionControl.LineChanges.Hosting.Actions;

interface

uses
  Atlas.VersionControl.Repository.Contract,
  Atlas.IDE.VersionControl.LineChanges.Contract.Watch,
  Atlas.IDE.VersionControl.LineChanges.Hosting.Services;

type
{$SCOPEDENUMS ON}
  /// <summary>Was sich mit einem Block tun lässt, in der Reihenfolge der Anzeige.</summary>
  TAtlasLineAction = (Revert, Shelve, Stage, CompareUnit);
{$SCOPEDENUMS OFF}

  /// <summary>Angebotene Befehle, in der Reihenfolge der Anzeige.</summary>
  TAtlasLineActionList = TArray<TAtlasLineAction>;

  /// <summary>Führt die Befehle zu einem Block der beobachteten Datei aus.</summary>
  TAtlasLineActions = class
  private
    FServices: TAtlasLineChangesServices;
    /// <summary>Stand der beobachteten Datei.</summary>
    FData: IAtlasLineWatch;
    /// <summary>Setzt den Block AChange zurück; meldet einen Fehler. False, wenn er im Puffer bleibt.</summary>
    function Revert(AChange: Integer): Boolean;
    /// <summary>Legt den Block AChange beiseite.</summary>
    procedure Shelve(AChange: Integer);
    /// <summary>Nimmt den Block AChange in den Staging-Bereich auf; meldet, wenn das nicht geht.</summary>
    procedure Stage(AChange: Integer);
  public
    /// <summary>Befehle zum Stand AData über die Dienste AServices.</summary>
    constructor Create(const AData: IAtlasLineWatch; const AServices: TAtlasLineChangesServices);
    /// <summary>Gilt der Vergleich zum Text, der jetzt im Editor steht, und gibt es den Block AChange? Läuft der
    /// Vergleich noch oder gibt es keinen Block (-1), steht das in der Meldungsansicht.</summary>
    function Check(AChange: Integer): Boolean;
    /// <summary>Befehle, die es jetzt für den Block AChange gibt.</summary>
    function Available(AChange: Integer): TAtlasLineActionList;
    /// <summary>Beschriftungen zu AActions.</summary>
    class function Captions(const AActions: TAtlasLineActionList): TArray<string>; static;
    /// <summary>Führt AAction für den Block AChange aus; ohne Block (-1) oder ohne Vergleich zum jetzigen Text eine
    /// Zeile in der Meldungsansicht.</summary>
    procedure Run(AAction: TAtlasLineAction; AChange: Integer);
    /// <summary>Block an der Zeile ALine (0-basiert); -1 ohne oder wenn der Vergleich nicht mehr gilt.</summary>
    function ChangeAt(ALine: Integer): Integer;
    /// <summary>Gehört „Block stagen“ in Menü und Befehlspalette? Nur mit Änderungsmarken (AMarks), eingeschalteter
    /// Funktion (ASetting) und unter Git; SVN kennt keinen Staging-Bereich.</summary>
    class function StageOffered(AMarks, ASetting: Boolean; AKind: TAtlasVcsKind): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Editor.Contract,
  Atlas.Plugin.Editor.LineChanges,
  Atlas.IDE.VersionControl.LineChanges.Hosting.Edits,
  Atlas.IDE.VersionControl.Framework.Hunks.Shelf,
  Atlas.Plugin.Editor.WorkspacePlan,
  Atlas.IDE.VersionControl.LineChanges.Contract.Staging,
  Atlas.IDE.VersionControl.LineChanges.Hosting.Texts;

const
  /// <summary>So viele Zeilen Umgebung je Seite hält ein beiseitegelegter Block fest, wie git.</summary>
  cContext = 3;
  cCaptions: array[TAtlasLineAction] of TAtlasVcsLineChangesTextId = (TAtlasVcsLineChangesTextId.ChangeRevert,
    TAtlasVcsLineChangesTextId.ChangeShelve, TAtlasVcsLineChangesTextId.ChangeStage,
    TAtlasVcsLineChangesTextId.CompareUnit);

  /// <summary>Meldungen, wenn der Block nicht neu im Staging-Bereich steht; Erfolg zeigen die Marken.</summary>
  cStageReports: array[TAtlasStageOutcome.UpToDate..TAtlasStageOutcome.Failed] of TAtlasVcsLineChangesTextId = (
    TAtlasVcsLineChangesTextId.StageUpToDate, TAtlasVcsLineChangesTextId.StageUnencodable,
    TAtlasVcsLineChangesTextId.StageMixed, TAtlasVcsLineChangesTextId.StageFailed);

/// <summary>Meldet mit AMessage, wenn AOutcome nicht heißt, dass der Block neu im Staging-Bereich steht.</summary>
procedure ReportStage(AOutcome: TAtlasStageOutcome; const AMessage: TProc<string>);
begin
  if AOutcome <> TAtlasStageOutcome.Staged then
  begin
    AMessage(TAtlasVcsLineChangesTexts.Text(cStageReports[AOutcome]));
  end;
end;

{ TAtlasLineActions }

constructor TAtlasLineActions.Create(const AData: IAtlasLineWatch; const AServices: TAtlasLineChangesServices);
begin
  inherited Create;
  FData := AData;
  FServices := AServices;
end;

function TAtlasLineActions.Check(AChange: Integer): Boolean;
begin
  Result := False;
  // Zuerst der Text: Sonst hieße es kurz nach dem Tippen, in der geänderten Zeile gebe es keinen Block, und die
  // Zeilennummern des Vergleichs träfen im Puffer andere Zeilen.
  if FData.Outdated then
  begin
    FServices.Message(TAtlasVcsLineChangesTexts.Text(TAtlasVcsLineChangesTextId.CompareRunning));
  end
  else if AChange < 0 then
  begin
    FServices.Message(TAtlasVcsLineChangesTexts.Text(TAtlasVcsLineChangesTextId.NoChangeHere));
  end
  else
  begin
    Result := FData.Fresh and (AChange <= High(FData.Changes));
  end;
end;

function TAtlasLineActions.Available(AChange: Integer): TAtlasLineActionList;
begin
  Result := TAtlasLineActionList.Create(TAtlasLineAction.Revert);
  if Assigned(FServices.Shelf.Ready) and FServices.Shelf.Ready() then
  begin
    Result := Result + TAtlasLineActionList.Create(TAtlasLineAction.Shelve);
  end;
  if FData.Compared.Stageable(AChange) then
  begin
    Result := Result + TAtlasLineActionList.Create(TAtlasLineAction.Stage);
  end;
  if FData.IsWorkingCopy and FServices.UnitCompare.Offers(FData.FileName) then
  begin
    Result := Result + TAtlasLineActionList.Create(TAtlasLineAction.CompareUnit);
  end;
end;

class function TAtlasLineActions.Captions(const AActions: TAtlasLineActionList): TArray<string>;
var
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, Length(AActions));
  for mIndex := 0 to High(AActions) do
  begin
    Result[mIndex] := TAtlasVcsLineChangesTexts.Text(cCaptions[AActions[mIndex]]);
  end;
end;

procedure TAtlasLineActions.Run(AAction: TAtlasLineAction; AChange: Integer);
begin
  // Nur zum Stand, den der Benutzer gesehen hat.
  if not Check(AChange) then
  begin
    Exit;
  end;
  case AAction of
    TAtlasLineAction.Revert:
      Revert(AChange);
    TAtlasLineAction.Shelve:
      Shelve(AChange);
    TAtlasLineAction.Stage:
      Stage(AChange);
    TAtlasLineAction.CompareUnit:
      FServices.UnitCompare.Editor();
  end;
end;

function TAtlasLineActions.Revert(AChange: Integer): Boolean;
var
  mEdit: TAtlasLineEdit;
  mError: string;
begin
  mEdit := TAtlasLineChanges.Revert(FData.Changes[AChange], FData.Lines, FData.Compared.LineBreak);
  // Ein Rückgängig-Schritt im Puffer (#397); Strg+Z stellt die Änderung wieder her.
  mError := FServices.CodeEdits.Apply(TAtlasLineEdits.InFile(FData.FileName, mEdit), TAtlasUnopenedPolicy.OpenInEditor,
    TAtlasVcsLineChangesTexts.Text(TAtlasVcsLineChangesTextId.ChangeRevertAction)).Error;
  Result := mError = '';
  if not Result then
  begin
    FServices.Message(TAtlasStrings.Fmt(TAtlasTextId.EditFailed, [mError]));
  end;
end;

procedure TAtlasLineActions.Shelve(AChange: Integer);
begin
  FServices.Shelf.Take(FData.FileName, FData.Base,
    TAtlasHunkShelf.Capture(FData.Changes[AChange], FData.Changes, FData.Lines, cContext),
    function: Boolean
    begin
      Result := Revert(AChange);
    end);
end;

procedure TAtlasLineActions.Stage(AChange: Integer);
var
  mMessage: TProc<string>;
begin
  if FData.Compared.InIndex(AChange) then
  begin
    ReportStage(TAtlasStageOutcome.UpToDate, FServices.Message);
    Exit;
  end;
  if not FData.Compared.Stageable(AChange) then
  begin
    FServices.Message(TAtlasVcsLineChangesTexts.Text(TAtlasVcsLineChangesTextId.StageNotHere));
    Exit;
  end;
  // Bis zur Antwort kann es dieses Objekt nicht mehr geben.
  mMessage := FServices.Message;
  if not FData.Stage(AChange,
    procedure(AOutcome: TAtlasStageOutcome)
    begin
      ReportStage(AOutcome, mMessage);
    end) then
  begin
    ReportStage(TAtlasStageOutcome.Failed, FServices.Message);
  end;
end;

function TAtlasLineActions.ChangeAt(ALine: Integer): Integer;
begin
  Result := -1;
  if FData.Fresh then
  begin
    Result := TAtlasLineChanges.ChangeAt(FData.Changes, ALine, Length(FData.Lines));
  end;
end;

class function TAtlasLineActions.StageOffered(AMarks, ASetting: Boolean; AKind: TAtlasVcsKind): Boolean;
begin
  Result := AMarks and ASetting and (AKind = TAtlasVcsKind.Git);
end;

end.
