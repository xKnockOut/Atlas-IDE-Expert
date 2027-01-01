/// <summary>Ersetzen der Atlas-Suche: einzeln, alle in einer Datei, über Dateien und mit Auswahl.</summary>
/// <remarks>
/// Ersetzen der Atlas-Suche (#893): „Ersetzen“ ersetzt den markierten Treffer und springt weiter; steht keiner
/// markiert, springt es nur. „Alle ersetzen“ ersetzt im Bereich: in einer Datei als ein Rückgängig-Schritt
/// (Schreiber der IDE), über Dateien über TAtlasIdeWorkspaceEdit mit dem Änderungsprotokoll (#721) nach einer
/// frischen Suche. „Auswählen …“ zeigt die Treffer mit Häkchen im Fenster „Atlas-Suche: Ersetzen“;
/// schreibgeschützte und seit der Suche geänderte Dateien werden gemeldet und übersprungen. Nur im
/// Hauptthread.</remarks>
unit Atlas.IDE.Search.Find.Hosting.Replacing;

interface

uses
  ToolsAPI,
  Atlas.IDE.Search.Find.Hosting.ReplaceFrame,
  Atlas.IDE.Search.Find.Hosting.Session,
  Atlas.IDE.Search.Find.Hosting.Counter,
  Atlas.IDE.Search.Find.Hosting.AcrossFiles,
  Atlas.IDE.Search.Find.Hosting.Stepping,
  Atlas.IDE.Search.Find.Contract,
  Atlas.IDE.Search.Find.Hosting.ReplaceWindow;

type
  /// <summary>Ersetzen in der Datei und über Dateien.</summary>
  TAtlasIdeSearchReplacing = class
  private
    FSession: TAtlasIdeSearchSession;
    FCounter: TAtlasIdeSearchCounter;
    FAcross: TAtlasIdeSearchAcrossFiles;
    FSteps: TAtlasIdeSearchSteps;
    FWindow: TAtlasIdeSearchReplaceWindow;
    /// <summary>Ersetzungen in einer Datei als ein Schritt (Puffer bzw. Dateien, #397, #721); '' oder der Fehler
    /// (gemeldet).</summary>
    function ApplyInFile(const AFileName: string; const ALines: TArray<string>;
      const AHits: TArray<TAtlasSearchHit>): string;
    /// <summary>Leiste offen, Editor da, Suche gültig (nach Sync) und nicht im Verlauf.</summary>
    function Ready(out AView: IOTAEditView): Boolean;
    /// <summary>Treffer ersetzen und weiter hinter dem neuen Text: Enthält er den Suchtext, wird er nicht gleich wieder
    /// gefunden.</summary>
    procedure ReplaceHit(const AView: IOTAEditView; const ALines: TArray<string>; const AHit: TAtlasSearchHit);
    /// <summary>Über Dateien: frisch suchen (Ergebnisse von vorhin können veraltet sein), dann alle Treffer ersetzen.
    /// </summary>
    procedure ReplaceAllFiles;
    /// <summary>Eine Datei: alle Treffer im Bereich als ein Rückgängig-Schritt (ein Schreiber der IDE).</summary>
    procedure ReplaceAllInFile(const AView: IOTAEditView);
    /// <summary>Eine Datei: ihre Treffer im Bereich als Liste für „Auswählen …“.</summary>
    procedure ChooseInFile(const AView: IOTAEditView);
    /// <summary>Verbindet „Ausgewählte ersetzen“ und den Doppelklick des Ersetzen-Fensters.</summary>
    procedure WireFrame(AFrame: TAtlasSearchReplaceFrame);
    /// <summary>Plan ausführen; Bericht „n Ersetzungen in m Dateien“, „keine“ oder der Fehler.</summary>
    function ApplyPlan(const APlan: TAtlasReplaceSummary): string;
  public
    /// <summary>Ersetzen für ASession; AAcross sucht über Dateien, ASteps springt weiter, AWindow zeigt die Treffer.
    /// </summary>
    constructor Create(ASession: TAtlasIdeSearchSession; ACounter: TAtlasIdeSearchCounter;
      AAcross: TAtlasIdeSearchAcrossFiles; ASteps: TAtlasIdeSearchSteps;
      AWindow: TAtlasIdeSearchReplaceWindow);
    /// <summary>Ersetzt den markierten Treffer und springt weiter; ohne markierten Treffer springt es nur.</summary>
    procedure Replace;
    /// <summary>Ersetzt alle Treffer im Bereich: in einer Datei oder über Dateien.</summary>
    procedure ReplaceAll;
    /// <summary>Zeigt die Treffer mit Häkchen im Fenster „Atlas-Suche: Ersetzen“.</summary>
    procedure Choose;
    /// <summary>Angehakte Treffer der Liste ersetzen.</summary>
    procedure ReplaceChosen;
    /// <summary>Bricht eine laufende Suche über Dateien ab.</summary>
    procedure Cancel;
    /// <summary>Vorschau der Ersetzung in der Leiste, sobald das Feld „Ersetzen“ erscheint.</summary>
    procedure ShowPreview;
  end;

implementation

uses
  System.SysUtils,
  Winapi.Windows,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Lsp.Session,
  Atlas.Text.Lines,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Search.Find.Hosting.Texts,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Files.Service,
  Atlas.IDE.Search.Find.Hosting.Editor,
  Atlas.IDE.Search.Find.Hosting.Services;

/// <summary>„12 Ersetzungen in 3 Dateien“.</summary>
function ReplacedText(AReplacements, AFiles: Integer): string;
begin
  Result := TAtlasFindStrings.Fmt(TAtlasFindTextId.SearchReplaced, [AReplacements,
    TAtlasIdeSearchSession.Plural(AReplacements, TAtlasFindTextId.SearchReplacementOne,
    TAtlasFindTextId.SearchReplacementMany), AFiles,
    TAtlasIdeSearchSession.Plural(AFiles, TAtlasFindTextId.SearchFileOne, TAtlasFindTextId.SearchFileMany)]);
end;

/// <summary>Schreibgeschützt: offener Puffer der IDE, sonst die Datei auf der Platte.</summary>
function IsReadOnlyFile(const AFileName: string): Boolean;
var
  mBuffer: IOTAEditBuffer;
  mAttributes: DWORD;
begin
  mBuffer := TAtlasIdeFiles.BufferOf(AFileName);
  if mBuffer <> nil then
  begin
    Exit(mBuffer.IsReadOnly);
  end;
  mAttributes := GetFileAttributes(PChar(AFileName));
  Result := (mAttributes <> INVALID_FILE_ATTRIBUTES) and ((mAttributes and FILE_ATTRIBUTE_READONLY) <> 0);
end;

/// <summary>Name des Rückgängig-Schritts für das Ersetzen von AQueryText durch AReplace.</summary>
function ReplaceAction(const AQueryText, AReplace: string): string;
begin
  Result := TAtlasFindStrings.Fmt(TAtlasFindTextId.SearchReplaceAction, [AQueryText, AReplace]);
end;

/// <summary>Schreibgeschützter Puffer: melden und True.</summary>
function RejectReadOnly(const AView: IOTAEditView): Boolean;
begin
  Result := AView.Buffer.IsReadOnly;
  if Result then
  begin
    TAtlasIdeSearchSession.Say(TAtlasFindStrings.Fmt(TAtlasFindTextId.SearchReplaceReadOnly,
      [ExtractFileName(AView.Buffer.FileName)]));
  end;
end;

/// <summary>Vorab melden, was übersprungen wird; Zusatz „n übersprungen“ für den Bericht.</summary>
function ReportSkipped(const APlan: TAtlasReplaceSummary): string;
var
  mFileName: string;
  mSkipped: Integer;
begin
  for mFileName in APlan.ReadOnly do
  begin
    TAtlasIdeSearchSession.Say(TAtlasFindStrings.Fmt(TAtlasFindTextId.SearchReplaceReadOnly, [mFileName]));
  end;
  for mFileName in APlan.Changed do
  begin
    TAtlasIdeSearchSession.Say(TAtlasFindStrings.Fmt(TAtlasFindTextId.SearchReplaceChanged, [mFileName]));
  end;
  Result := '';
  mSkipped := Length(APlan.ReadOnly) + Length(APlan.Changed);
  if mSkipped > 0 then
  begin
    Result := ' · ' + TAtlasFindStrings.Fmt(TAtlasFindTextId.SearchReplaceSkipped, [mSkipped]);
  end;
end;

{ TAtlasIdeSearchReplacing }

constructor TAtlasIdeSearchReplacing.Create(ASession: TAtlasIdeSearchSession; ACounter: TAtlasIdeSearchCounter;
  AAcross: TAtlasIdeSearchAcrossFiles; ASteps: TAtlasIdeSearchSteps;
  AWindow: TAtlasIdeSearchReplaceWindow);
begin
  inherited Create;
  FSession := ASession;
  FCounter := ACounter;
  FAcross := AAcross;
  FSteps := ASteps;
  FWindow := AWindow;
end;

function TAtlasIdeSearchReplacing.ApplyInFile(const AFileName: string; const ALines: TArray<string>;
  const AHits: TArray<TAtlasSearchHit>): string;
begin
  Result := FindLogic.ReplaceInFile(AFileName, ALines, AHits, FSession.Last,
    FSession.ReplaceText, ReplaceAction(FSession.Last.Text, FSession.ReplaceText));
  if Result <> '' then
  begin
    FSession.Say(TAtlasStrings.Fmt(TAtlasTextId.EditFailed, [Result]));
  end;
end;

function TAtlasIdeSearchReplacing.Ready(out AView: IOTAEditView): Boolean;
begin
  FSession.SaveHistories;
  Result := (FSession.Bar <> nil) and TAtlasIdeSearchEditor.TopView(AView);
  if not Result then
  begin
    Exit;
  end;
  FSteps.Sync(False);
  Result := not FSession.Bar.HasError and not FSession.Last.IsEmpty;
  // Im Verlauf (#2289) gibt es nichts zu ersetzen; die Treffer von heute sind dort nur zum Vergleich markiert.
  if Result and FindVcsHistory.IsHistory(FSession.Last.Scope) then
  begin
    FSession.Notice(TAtlasFindStrings.Text(TAtlasFindTextId.HistoryNoReplace));
    Result := False;
  end;
end;

procedure TAtlasIdeSearchReplacing.ReplaceHit(const AView: IOTAEditView; const ALines: TArray<string>;
  const AHit: TAtlasSearchHit);
var
  mNewText, mLineText: string;
  mLines: TArray<string>;
  mTarget: TOTAEditPos;
begin
  mNewText := FindLogic.ReplacementText(ALines, AHit, FSession.Last, FSession.ReplaceText);
  if ApplyInFile(AView.Buffer.FileName, ALines, [AHit]) <> '' then
  begin
    Exit;
  end;
  mLines := TTextLines.SplitLines(TAtlasEditorBuffer.Text(AView.Buffer));
  mLineText := '';
  if AHit.Line <= High(mLines) then
  begin
    mLineText := mLines[AHit.Line];
  end;
  mTarget.Line := AHit.Line + 1;
  mTarget.Col := TLspSession.IndexToColumn(mLineText, AHit.Character + Length(mNewText),
    TAtlasEditorBuffer.TabWidth(AView.Buffer));
  AView.Block.Reset;
  AView.CursorPos := mTarget;
  FSession.Repaint;
  FSteps.TryNext(False, False);
end;

procedure TAtlasIdeSearchReplacing.ReplaceAllFiles;
begin
  FAcross.Start(FSession.Files.Listed,
    procedure
    var
      mIndex: Integer;
    begin
      if FSession.Files.List = nil then
      begin
        Exit;
      end;
      for mIndex := 0 to High(FSession.Files.List.Results) do
      begin
        FSession.Files.List.SetFileChecked(mIndex, True);
      end;
      ReplaceChosen;
    end);
end;

procedure TAtlasIdeSearchReplacing.ReplaceAllInFile(const AView: IOTAEditView);
var
  mLines: TArray<string>;
  mHits: TArray<TAtlasSearchHit>;
  mError: string;
  mLast: TAtlasSearchQuery;
begin
  mLast := FSession.Last;
  mLines := TTextLines.SplitLines(TAtlasEditorBuffer.Text(AView.Buffer));
  mHits := nil;
  if not mLast.Area.IsEmpty then
  begin
    mHits := FindLogic.FindAll(mLines, mLast.Text, mLast.Options, mLast.Area);
  end;
  if Length(mHits) = 0 then
  begin
    FSession.Notice(TAtlasFindStrings.Text(TAtlasFindTextId.SearchReplaceNone));
    Exit;
  end;
  if RejectReadOnly(AView) then
  begin
    Exit;
  end;
  mError := ApplyInFile(AView.Buffer.FileName, mLines, mHits);
  if mError <> '' then
  begin
    FSession.Notice(TAtlasStrings.Fmt(TAtlasTextId.EditFailed, [mError]));
    Exit;
  end;
  FSession.Notice(ReplacedText(Length(mHits), 1));
  FSession.Repaint;
  FCounter.Update;
end;

procedure TAtlasIdeSearchReplacing.ChooseInFile(const AView: IOTAEditView);
var
  mItem: TAtlasFileHits;
  mLast: TAtlasSearchQuery;
begin
  FAcross.Drop;
  mLast := FSession.Last;
  mItem := FindLogic.SearchText(AView.Buffer.FileName, TAtlasEditorBuffer.Text(AView.Buffer), mLast);
  mItem.Hits := nil;
  if not mLast.Area.IsEmpty then
  begin
    mItem.Hits := FindLogic.FindAll(mItem.Lines, mLast.Text, mLast.Options, mLast.Area);
  end;
  FSession.Files.List := FindLogic.NewReplaceList(mLast, FSession.ReplaceText);
  FSession.Files.List.Add(mItem);
  FSession.Files.Done := True;
end;

procedure TAtlasIdeSearchReplacing.WireFrame(AFrame: TAtlasSearchReplaceFrame);
begin
  AFrame.OnReplace :=
    procedure
    begin
      TAtlasGuard.Run(TAtlasFeature.Search,
        procedure
        begin
          ReplaceChosen;
        end);
    end;
  AFrame.OnOpen :=
    procedure(const AFileName: string; ALine, ACharacter: Integer)
    begin
      TAtlasGuard.Run(TAtlasFeature.Search,
        procedure
        begin
          FAcross.OpenHit(AFileName, ALine, ACharacter);
        end);
    end;
  AFrame.SetNotice('');
end;

function TAtlasIdeSearchReplacing.ApplyPlan(const APlan: TAtlasReplaceSummary): string;
var
  mError: string;
  mList: IAtlasReplaceList;
begin
  if APlan.Replacements = 0 then
  begin
    Exit(TAtlasFindStrings.Text(TAtlasFindTextId.SearchReplaceNone));
  end;
  mList := FSession.Files.List;
  mError := mList.Apply(ReplaceAction(mList.Query.Text, mList.Replace));
  if mError <> '' then
  begin
    FSession.Say(TAtlasStrings.Fmt(TAtlasTextId.EditFailed, [mError]));
    Result := TAtlasStrings.Fmt(TAtlasTextId.EditFailed, [mError]);
  end
  else
  begin
    Result := ReplacedText(APlan.Replacements, APlan.Files);
  end;
end;

procedure TAtlasIdeSearchReplacing.Replace;
var
  mView: IOTAEditView;
  mText: string;
  mLines: TArray<string>;
  mArea: TAtlasSearchArea;
  mHits: TArray<TAtlasSearchHit>;
  mIndex: Integer;
begin
  if not Ready(mView) then
  begin
    Exit;
  end;
  mText := TAtlasEditorBuffer.Text(mView.Buffer);
  mLines := TTextLines.SplitLines(mText);
  mHits := nil;
  if TAtlasIdeSearchEditor.AreaOf(mText, FSession.Last, TAtlasIdeSearchEditor.CursorOf(mView, mLines), mArea) then
  begin
    mHits := FindLogic.FindAll(mLines, FSession.Last.Text, FSession.Last.Options, mArea);
  end;
  mIndex := TAtlasIdeSearchEditor.MarkedHit(mView, mLines, mHits);
  // Kein Treffer markiert: erst hinspringen, der nächste Klick ersetzt.
  if mIndex < 0 then
  begin
    FSteps.TryNext(False, False);
  end
  else if not RejectReadOnly(mView) then
  begin
    ReplaceHit(mView, mLines, mHits[mIndex]);
  end;
end;

procedure TAtlasIdeSearchReplacing.ReplaceAll;
var
  mView: IOTAEditView;
begin
  if not Ready(mView) then
  begin
    Exit;
  end;
  if FindLogic.SpansFiles(FSession.Last.Scope) then
  begin
    ReplaceAllFiles;
  end
  else
  begin
    ReplaceAllInFile(mView);
  end;
end;

procedure TAtlasIdeSearchReplacing.Choose;
var
  mView: IOTAEditView;
  mFrame: TAtlasSearchReplaceFrame;
begin
  if not Ready(mView) then
  begin
    Exit;
  end;
  mFrame := FWindow.Open;
  if mFrame = nil then
  begin
    Exit;
  end;
  WireFrame(mFrame);
  if not FindLogic.SpansFiles(FSession.Last.Scope) then
  begin
    ChooseInFile(mView);
  end
  else if not FSession.FilesCurrent then
  begin
    FAcross.Start(FSession.Files.Listed, nil);
  end;
  FAcross.RefreshReplaceWindow('');
end;

procedure TAtlasIdeSearchReplacing.ReplaceChosen;
var
  mPlan: TAtlasReplaceSummary;
  mReport: string;
begin
  if FSession.Files.List = nil then
  begin
    Exit;
  end;
  FSession.Files.List.Replace := FSession.ReplaceText;
  mPlan := FSession.Files.List.Plan(
    function(const AFileName: string): Boolean
    begin
      Result := IsReadOnlyFile(AFileName);
    end,
    function(const AFileName: string): string
    begin
      Result := FindCurrentText(AFileName);
    end);
  mReport := ReportSkipped(mPlan);
  mReport := ApplyPlan(mPlan) + mReport;
  FSession.Say(mReport);
  FSession.Notice(mReport);
  // Die Ergebnisse stimmen nicht mehr: vergessen, das Fenster zeigt die Meldung.
  FAcross.Drop;
  FAcross.RefreshReplaceWindow(mReport);
  FSession.Repaint;
  if FSession.BarOpen and FindLogic.SpansFiles(FSession.Last.Scope) then
  begin
    FAcross.Schedule;
  end;
  FCounter.Update;
end;

procedure TAtlasIdeSearchReplacing.ShowPreview;
begin
  FCounter.Preview;
end;

procedure TAtlasIdeSearchReplacing.Cancel;
begin
  FAcross.Search.Cancel;
end;

end.
