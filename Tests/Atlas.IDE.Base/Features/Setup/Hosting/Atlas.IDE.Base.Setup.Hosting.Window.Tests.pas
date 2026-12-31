unit Atlas.IDE.Base.Setup.Hosting.Window.Tests;

// Fenster „Atlas-Einrichtung“ (#625): Texte je Befund, ein Knopf je gelbem
// oder rotem Punkt, „Warum?“ erklärt im Fenster, die übrigen Knöpfe rufen
// OnFix, Unterzeilen je Projekt mit Balken, Prozent und Stufe (#2142), Bericht
// und Einstieg „Probier es aus“.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasSetupWindowTests = class
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure TextsFollowFindings;
    [Test]
    procedure ButtonOnlyForNonGreenPoints;
    [Test]
    procedure OverlapsExplainedLineByLine;
    /// <summary>#2993: Zeile der Index-Lücken in beiden Sprachen und „Warum?“ mit einer Zeile je genannter Unit.</summary>
    [Test]
    procedure IndexGapsExplainedLineByLine;
    [Test]
    procedure FixButtonCallsOnFix;
    [Test]
    procedure WhyExplainsInTheWindow;
    /// <summary>„Ganze Liste“ erklärt im Fenster und öffnet den Bericht über OnFix.</summary>
    [Test]
    procedure FullListExplainsAndOpensReport;
    [Test]
    procedure ProjectsBecomeSubLines;
    /// <summary>#2142: Stand je Projekt mit Prozent, Stufe oder „wartet“ und Füllung des Balkens.</summary>
    [Test]
    procedure ProjectStatusShowsPercentAndStage;
    [Test]
    procedure ReportLinesAndProgress;
    [Test]
    procedure ShowAtStartWithoutEcho;
    /// <summary>Dialogschrift und IDE-Thema über TAtlasDialog; ein Themenwechsel holt die neuen Farben.</summary>
    [Test]
    procedure FollowsIdeTheme;
    /// <summary>Breiter gezogen: Knöpfe bleiben rechts, die Höhe folgt dem Inhalt, schmaler als die Vorgabe geht
    /// es nicht.</summary>
    [Test]
    procedure WidthFollowsWindow;
    /// <summary>#2372: Bei der kleinsten Breite schneidet das Fenster weder eine Zeile vor ihrem Knopf noch den Text
    /// des Häkchens vor „Bericht kopieren“ ab, auf Englisch wie auf Deutsch.</summary>
    [Test]
    procedure NoTextCutAtMinimumWidth;
    /// <summary>Viele Projekte: Das Fenster bleibt im Arbeitsbereich, die Fußzeile bleibt sichtbar.</summary>
    [Test]
    procedure ManyProjectsStayOnScreen;
    /// <summary>Viele Projekte: Mausrad und Bild auf/ab rollen bis zur letzten Prüfung, ein neuer Stand behält die
    /// Stelle.</summary>
    [Test]
    procedure ManyProjectsScroll;
    /// <summary>Nach unten gerollt, dann wenige Projekte: Auch ein erst jetzt sichtbarer Knopf steht an seiner
    /// Zeile.</summary>
    [Test]
    procedure FewerProjectsAfterScrolling;
    /// <summary>Passt alles auf den Bildschirm, gibt es keine Bildlaufleiste.</summary>
    [Test]
    procedure FewProjectsNeedNoScrolling;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  System.Types,
  Vcl.Forms,
  Atlas.Plugin.Style.Palette,
  Atlas.Plugin.Status.Contract,
  Atlas.Plugin.Status.Lines,
  Atlas.IDE.Base.Framework.Setup.Checklist,
  Atlas.IDE.Base.Framework.Setup.Extensions,
  Atlas.Plugin.Localization.Strings,
  Vcl.Graphics,
  Atlas.Vcl.Theme.Service,
  Atlas.IDE.Base.Setup.Hosting.Texts,
  Atlas.IDE.Base.Setup.Hosting.Window;

type
  /// <summary>Tasten und Mausrad ohne sichtbares Fenster.</summary>
  TAtlasSetupWindowAccess = class(TAtlasSetupWindow);

var
  Language: TAtlasLanguage;

function Input: TAtlasSetupInput;
var
  mWorkspace: TAtlasSetupWorkspace;
begin
  Result := Default(TAtlasSetupInput);
  Result.ServerFound := True;
  Result.Server.Phase := TAtlasServerPhase.Running;
  Result.Server.Version := '0.1.0';
  Result.PluginVersion := '0.1.0';
  Result.BdsVersion := '37.0';
  Result.Platform := 'Win64';
  Result.Projects := ['Kunden', 'Export'];
  Result.Status.Known := True;
  Result.Status.Units := 1569;
  mWorkspace := Default(TAtlasSetupWorkspace);
  mWorkspace.Name := 'Kunden';
  mWorkspace.Done := True;
  mWorkspace.LibraryCacheBytes := 0;
  Result.Status.Workspaces := [mWorkspace];
  Result.ErrorInsight := True;
  Result.AtlasProblems := True;
end;

{ TAtlasSetupWindowTests }

procedure TAtlasSetupWindowTests.Setup;
begin
  Language := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
end;

procedure TAtlasSetupWindowTests.TearDown;
begin
  TAtlasStrings.Language := Language;
end;

procedure TAtlasSetupWindowTests.TextsFollowFindings;
var
  mResults: TArray<TAtlasSetupResult>;
begin
  mResults := TAtlasSetupChecklist.Evaluate(Input);
  Assert.AreEqual('Server gefunden, gestartet, Version passt', TAtlasSetupTexts.ResultText(mResults[0]));
  Assert.AreEqual('AtlasServer 0.1.0', TAtlasSetupTexts.DetailText(mResults[0]));
  Assert.AreEqual('Delphi 13 (37.0) erkannt', TAtlasSetupTexts.ResultText(mResults[1]));
  Assert.AreEqual('Plattform Win64', TAtlasSetupTexts.DetailText(mResults[1]));
  Assert.AreEqual('Projektgruppe: 1 von 2 Projekten nicht im Index (Export)',
    TAtlasSetupTexts.ResultText(mResults[2]));
  Assert.AreEqual('Bibliotheks-Cache fehlt, erster Start dauert länger', TAtlasSetupTexts.ResultText(mResults[3]));
  Assert.AreEqual('Error Insight der IDE ist noch an (doppelte Meldungen)', TAtlasSetupTexts.ResultText(mResults[4]));
  Assert.AreEqual('Tastenkürzel ohne Konflikt', TAtlasSetupTexts.ResultText(mResults[5]));
  Assert.AreEqual('Keine andere Erweiterung zeichnet dasselbe wie Atlas', TAtlasSetupTexts.ResultText(mResults[6]));
  Assert.AreEqual('Index-Lücken: nicht erhoben', TAtlasSetupTexts.ResultText(mResults[7]));
  Assert.AreEqual('Server-Pfad wählen…', TAtlasSetupTexts.FixCaption(TAtlasSetupFix.ChooseServerPath));
  Assert.AreEqual('Index neu aufbauen', TAtlasSetupTexts.FixCaption(TAtlasSetupFix.RebuildIndex));
  Assert.AreEqual('Error Insight abschalten', TAtlasSetupTexts.FixCaption(TAtlasSetupFix.DisableErrorInsight));
  Assert.AreEqual('', TAtlasSetupTexts.FixCaption(TAtlasSetupFix.None));
end;

procedure TAtlasSetupWindowTests.OverlapsExplainedLineByLine;
var
  mData: TAtlasSetupInput;
  mResult: TAtlasSetupResult;
begin
  mData := Input;
  mData.Overlaps := TArray<TAtlasExtensionOverlap>.Create(TAtlasExtensionOverlap.CnPackBrackets,
    TAtlasExtensionOverlap.MmxStructure);
  mResult := TAtlasSetupChecklist.CheckExtensions(mData);
  Assert.AreEqual('2 Funktionen überschneiden sich mit anderen Erweiterungen', TAtlasSetupTexts.ResultText(mResult));
  Assert.AreEqual('Warum?', TAtlasSetupTexts.FixCaption(mResult.Fix));
  Assert.AreEqual(TAtlasSetupStrings.Text(TAtlasSetupTextId.SetupWhyExtensions) + sLineBreak +
    '- CnPack: Klammerhervorhebung und Atlas-Klammerfarben' + sLineBreak +
    '- MMX: Strukturhervorhebung und Atlas-Blocklinien', TAtlasSetupTexts.WhyText(mResult));
end;

procedure TAtlasSetupWindowTests.IndexGapsExplainedLineByLine;
var
  mData: TAtlasSetupInput;
  mResult: TAtlasSetupResult;
begin
  mData := Input;
  mData.Status.GapsKnown := True;
  mResult := TAtlasSetupChecklist.CheckIndexGaps(mData);
  Assert.AreEqual('Index ohne Lücken bei den uses der Projekt-Units', TAtlasSetupTexts.ResultText(mResult));
  Assert.AreEqual('', TAtlasSetupTexts.FixCaption(mResult.Fix), 'Ohne Lücken kein Knopf');
  mData.Status.GapCount := 3;
  mData.Status.Gaps := [TAtlasSetupGap.Create('Vcl.Forms', 'notOnPaths', 12),
    TAtlasSetupGap.Create('ToolsAPI', 'compiledOnly', 4), TAtlasSetupGap.Create('Neu.Unit', 'später', 1)];
  mResult := TAtlasSetupChecklist.CheckIndexGaps(mData);
  Assert.AreEqual('Index: 3 Units aus uses fehlen, Prüfregeln prüfen dort teilweise',
    TAtlasSetupTexts.ResultText(mResult));
  Assert.AreEqual('Ganze Liste', TAtlasSetupTexts.FixCaption(mResult.Fix));
  Assert.AreEqual(TAtlasSetupStrings.Text(TAtlasSetupTextId.SetupWhyIndexGaps) + sLineBreak +
    '- Vcl.Forms (nicht auf den Suchpfaden, Nutzer: 12)' + sLineBreak +
    '- ToolsAPI (nur als .dcu, Nutzer: 4)' + sLineBreak +
    '- Neu.Unit (anderer Grund, Nutzer: 1)' + sLineBreak + sLineBreak +
    TAtlasSetupStrings.Text(TAtlasSetupTextId.SetupWhyIndexGapsMore), TAtlasSetupTexts.WhyText(mResult));
  TAtlasStrings.Language := TAtlasLanguage.English;
  Assert.AreEqual('Index: 3 units from uses are missing, some rules check only partly there',
    TAtlasSetupTexts.ResultText(mResult));
  Assert.Contains(TAtlasSetupTexts.WhyText(mResult), '- Vcl.Forms (not on the search paths, users: 12)');
end;

procedure TAtlasSetupWindowTests.ButtonOnlyForNonGreenPoints;
var
  mWindow: TAtlasSetupWindow;
  mResults: TArray<TAtlasSetupResult>;
  mIndex: Integer;
begin
  mResults := TAtlasSetupChecklist.Evaluate(Input);
  mWindow := TAtlasSetupWindow.CreateSetup(nil, TAtlasColors.Light);
  try
    mWindow.SetResults(mResults);
    for mIndex := 0 to High(mResults) do
    begin
      Assert.AreEqual<Boolean>(mResults[mIndex].State <> TAtlasStatusState.Green, mWindow.FixButtons[mIndex].Visible,
        'Knopf genau bei gelb oder rot: ' + IntToStr(mIndex));
    end;
    Assert.AreEqual('Jetzt aufbauen', mWindow.FixButtons[3].Caption);
    Assert.AreEqual(TAtlasSetupStrings.Text(TAtlasSetupTextId.SetupCopy), mWindow.CopyButton.Caption);
    Assert.AreEqual(TAtlasSetupStrings.Text(TAtlasSetupTextId.SetupRecheck), mWindow.RecheckButton.Caption);
  finally
    mWindow.Free;
  end;
end;

procedure TAtlasSetupWindowTests.FixButtonCallsOnFix;
var
  mWindow: TAtlasSetupWindow;
  mFixed: TAtlasSetupFix;
  mCopied, mRechecked: Integer;
begin
  mFixed := TAtlasSetupFix.None;
  mCopied := 0;
  mRechecked := 0;
  mWindow := TAtlasSetupWindow.CreateSetup(nil, TAtlasColors.Dark);
  try
    mWindow.SetResults(TAtlasSetupChecklist.Evaluate(Input));
    mWindow.OnFix :=
      procedure(AResult: TAtlasSetupResult)
      begin
        mFixed := AResult.Fix;
      end;
    mWindow.OnCopy :=
      procedure
      begin
        Inc(mCopied);
      end;
    mWindow.OnRecheck :=
      procedure
      begin
        Inc(mRechecked);
      end;
    mWindow.FixButtons[4].Click;
    Assert.AreEqual(Ord(TAtlasSetupFix.DisableErrorInsight), Ord(mFixed));
    mWindow.CopyButton.Click;
    mWindow.RecheckButton.Click;
    Assert.AreEqual(1, mCopied);
    Assert.AreEqual(1, mRechecked);
  finally
    mWindow.Free;
  end;
end;

procedure TAtlasSetupWindowTests.WhyExplainsInTheWindow;
var
  mWindow: TAtlasSetupWindow;
  mData: TAtlasSetupInput;
  mCalled: Boolean;
  mHeight_: Integer;
begin
  mData := Input;
  mData.Platform := '';
  mCalled := False;
  mWindow := TAtlasSetupWindow.CreateSetup(nil, TAtlasColors.Light);
  try
    mWindow.SetResults(TAtlasSetupChecklist.Evaluate(mData));
    mWindow.OnFix :=
      procedure(AResult: TAtlasSetupResult)
      begin
        mCalled := True;
      end;
    mHeight_ := mWindow.ClientHeight;
    Assert.AreEqual('Warum?', mWindow.FixButtons[1].Caption);
    mWindow.FixButtons[1].Click;
    Assert.IsFalse(mCalled, '„Warum?“ erklärt nur');
    Assert.AreEqual(TAtlasSetupStrings.Text(TAtlasSetupTextId.SetupWhyDelphiNoProject), mWindow.Note);
    Assert.IsTrue(mWindow.ClientHeight > mHeight_, 'Platz für die Erklärung');
  finally
    mWindow.Free;
  end;
end;

procedure TAtlasSetupWindowTests.FullListExplainsAndOpensReport;
var
  mWindow: TAtlasSetupWindow;
  mData: TAtlasSetupInput;
  mResults: TArray<TAtlasSetupResult>;
  mFix: TAtlasSetupFix;
begin
  mData := Input;
  mData.Status.GapsKnown := True;
  mData.Status.GapCount := 1;
  mData.Status.Gaps := [TAtlasSetupGap.Create('Vcl.Forms', 'notOnPaths', 2)];
  mResults := TAtlasSetupChecklist.Evaluate(mData);
  mFix := TAtlasSetupFix.None;
  mWindow := TAtlasSetupWindow.CreateSetup(nil, TAtlasColors.Light);
  try
    mWindow.SetResults(mResults);
    mWindow.OnFix :=
      procedure(AResult: TAtlasSetupResult)
      begin
        mFix := AResult.Fix;
      end;
    Assert.AreEqual('Ganze Liste', mWindow.FixButtons[High(mResults)].Caption);
    mWindow.FixButtons[High(mResults)].Click;
    Assert.AreEqual(Ord(TAtlasSetupFix.ShowIndexGaps), Ord(mFix), 'Bericht öffnen');
    Assert.AreEqual(TAtlasSetupTexts.WhyText(mResults[High(mResults)]), mWindow.Note, 'Erklärung bleibt');
  finally
    mWindow.Free;
  end;
  mResults := nil;
end;

procedure TAtlasSetupWindowTests.ProjectsBecomeSubLines;
var
  mWindow: TAtlasSetupWindow;
  mData: TAtlasSetupInput;
  mHeight1: Integer;
begin
  mData := Input;
  mData.Projects := nil;
  mWindow := TAtlasSetupWindow.CreateSetup(nil, TAtlasColors.Light);
  try
    mData.Status.Workspaces := nil;
    mWindow.SetResults(TAtlasSetupChecklist.Evaluate(mData));
    mHeight1 := mWindow.ClientHeight;
    mWindow.SetResults(TAtlasSetupChecklist.Evaluate(Input));
    Assert.IsTrue(mWindow.ClientHeight > mHeight1, 'zwei Projektzeilen unter dem Index');
    Assert.AreEqual('Kunden: fertig', TAtlasSetupTexts.ProjectText(mWindow.Results[2].Projects[0]));
    Assert.AreEqual('Export: fehlt im Index', TAtlasSetupTexts.ProjectText(mWindow.Results[2].Projects[1]));
  finally
    mWindow.Free;
  end;
end;

procedure TAtlasSetupWindowTests.ProjectStatusShowsPercentAndStage;
var
  mProject: TAtlasSetupProject;
begin
  mProject := TAtlasSetupProject.Create('Lager', TAtlasSetupProjectState.Building);
  Assert.AreEqual('wird aufgebaut', TAtlasSetupTexts.ProjectStatus(mProject), 'älterer Server');
  Assert.AreEqual(0, TAtlasSetupTexts.ProjectBar(mProject), 'leere Spur');
  mProject.Indexing.Active := True;
  mProject.Indexing.Percent := 62;
  mProject.Indexing.Stage := TAtlasSetupIndexStage.SearchPaths;
  Assert.AreEqual('62 % · Suchpfade', TAtlasSetupTexts.ProjectStatus(mProject));
  Assert.AreEqual('Lager: 62 % · Suchpfade', TAtlasSetupTexts.ProjectText(mProject));
  Assert.AreEqual(62, TAtlasSetupTexts.ProjectBar(mProject));
  mProject.Indexing.Waiting := True;
  mProject.Indexing.Percent := 18;
  Assert.AreEqual('18 % · wartet', TAtlasSetupTexts.ProjectStatus(mProject));
  mProject.Indexing.Waiting := False;
  mProject.Indexing.Percent := -1;
  mProject.Indexing.Stage := TAtlasSetupIndexStage.Library_;
  Assert.AreEqual('Bibliothek', TAtlasSetupTexts.ProjectStatus(mProject));
  TAtlasStrings.Language := TAtlasLanguage.English;
  Assert.AreEqual('library', TAtlasSetupTexts.ProjectStatus(mProject));
  TAtlasStrings.Language := TAtlasLanguage.German;
  Assert.AreEqual(100, TAtlasSetupTexts.ProjectBar(TAtlasSetupProject.Create('Kunden',
    TAtlasSetupProjectState.Done)));
  Assert.AreEqual(-1, TAtlasSetupTexts.ProjectBar(TAtlasSetupProject.Create('Neu',
    TAtlasSetupProjectState.Missing)), 'fehlt: kein Balken');
end;

procedure TAtlasSetupWindowTests.ReportLinesAndProgress;
var
  mResults: TArray<TAtlasSetupResult>;
  mLines: TArray<TAtlasSetupReportLine>;
begin
  mResults := TAtlasSetupChecklist.Evaluate(Input);
  Assert.AreEqual('5 von 8 erledigt', TAtlasSetupTexts.ProgressText(mResults));
  mLines := TAtlasSetupTexts.ReportLines(mResults);
  // Acht Prüfungen und zwei Projekte.
  Assert.AreEqual(10, Integer(Length(mLines)));
  Assert.AreEqual('Server gefunden, gestartet, Version passt (AtlasServer 0.1.0)', mLines[0].Text);
  Assert.IsTrue(mLines[3].Indent);
  Assert.AreEqual('Kunden: fertig', mLines[3].Text);
end;

procedure TAtlasSetupWindowTests.ShowAtStartWithoutEcho;
var
  mWindow: TAtlasSetupWindow;
  mCalls: Integer;
  mLast: Boolean;
begin
  mCalls := 0;
  mLast := True;
  mWindow := TAtlasSetupWindow.CreateSetup(nil, TAtlasColors.Light);
  try
    mWindow.OnShowAtStart :=
      procedure(AValue: Boolean)
      begin
        Inc(mCalls);
        mLast := AValue;
      end;
    mWindow.SetShowAtStart(False);
    Assert.AreEqual(0, mCalls, 'Setzen aus der IDE-Schicht meldet nichts zurück');
    Assert.IsFalse(mWindow.ShowAtStartBox.Checked);
    mWindow.ShowAtStartBox.Checked := True;
    Assert.AreEqual(1, mCalls);
    Assert.IsTrue(mLast);
    mWindow.SetTryKey('Strg+J');
    Assert.AreEqual('Strg+J', mWindow.TryKey);
  finally
    mWindow.Free;
  end;
end;

procedure TAtlasSetupWindowTests.FollowsIdeTheme;
var
  mWindow: TAtlasSetupWindow;
  mDark: TAtlasColors;
begin
  mDark := TAtlasColors.Dark;
  mWindow := TAtlasSetupWindow.CreateSetup(nil, TAtlasColors.Light);
  try
    Assert.AreEqual(TAtlasUiTheme.cFontName, string(mWindow.Font.Name));
    Assert.IsTrue(TAtlasUiTheme.Subscribed(mWindow), 'meldet sich beim Themendienst an');
    TAtlasUiTheme.Install(
      function: TAtlasColors
      begin
        Result := TAtlasColors.Dark;
      end, nil, nil);
    try
      TAtlasUiTheme.Changed;
    finally
      TAtlasUiTheme.Uninstall;
    end;
    Assert.AreEqual(Integer(TColor(mDark.Surface)), Integer(mWindow.Color), 'Fläche im neuen Thema');
  finally
    mWindow.Free;
  end;
end;

procedure TAtlasSetupWindowTests.WidthFollowsWindow;
var
  mWindow: TAtlasSetupWindow;
  mWidth, mHeight, mGap, mStep: Integer;
begin
  mWindow := TAtlasSetupWindow.CreateSetup(nil, TAtlasColors.Light);
  try
    mWindow.SetResults(TAtlasSetupChecklist.Evaluate(Input));
    mStep := mWindow.ScaleValue(200);
    mWidth := mWindow.ClientWidth;
    mHeight := mWindow.ClientHeight;
    mGap := mWindow.ClientWidth - mWindow.CloseButton.Left - mWindow.CloseButton.Width;
    mWindow.Width := mWindow.Width + mStep;
    Assert.AreEqual(mWidth + mStep, mWindow.ClientWidth, 'breiter gezogen');
    Assert.AreEqual(mGap, mWindow.ClientWidth - mWindow.CloseButton.Left - mWindow.CloseButton.Width,
      'Schließen bleibt am rechten Rand');
    Assert.AreEqual(mGap, mWindow.ClientWidth - mWindow.FixButtons[3].Left - mWindow.FixButtons[3].Width,
      'Knopf der Prüfung bleibt am rechten Rand');
    mWindow.Height := mWindow.Height + mStep;
    Assert.AreEqual(mHeight, mWindow.ClientHeight, 'Höhe folgt dem Inhalt');
    mWindow.Width := mWindow.Width - 2 * mStep;
    Assert.AreEqual(mWidth, mWindow.ClientWidth, 'nicht schmaler als die Vorgabe');
  finally
    mWindow.Free;
  end;
end;

procedure AssertTextsFit(ALanguage: TAtlasLanguage);
const
  cTextLeft = 34;
  cDetailGap = 10;
  cFixButtonGap = 8;
  cEdge = 12;
  cCheckBoxWidth = 24;
var
  mWindow: TAtlasSetupWindow;
  mResults: TArray<TAtlasSetupResult>;
  mIndex, mRight, mNeeded: Integer;
  mDetail: string;
begin
  TAtlasStrings.Language := ALanguage;
  mWindow := TAtlasSetupWindow.CreateSetup(nil, TAtlasColors.Light);
  try
    mResults := TAtlasSetupChecklist.Evaluate(Input);
    mWindow.SetResults(mResults);
    mWindow.Width := 0;
    mWindow.Canvas.Font := mWindow.Font;
    for mIndex := 0 to High(mResults) do
    begin
      mRight := mWindow.ClientWidth - mWindow.ScaleValue(cEdge);
      if mWindow.FixButtons[mIndex].Visible then
      begin
        mRight := mWindow.FixButtons[mIndex].Left - mWindow.ScaleValue(cFixButtonGap);
      end;
      mNeeded := mWindow.ScaleValue(cTextLeft) +
        mWindow.Canvas.TextWidth(TAtlasSetupTexts.ResultText(mResults[mIndex]));
      mDetail := TAtlasSetupTexts.DetailText(mResults[mIndex]);
      if mDetail <> '' then
      begin
        Inc(mNeeded, mWindow.ScaleValue(cDetailGap) + mWindow.Canvas.TextWidth(mDetail));
      end;
      Assert.IsTrue(mNeeded <= mRight, Format('Zeile %d passt (%d <= %d)', [mIndex, mNeeded, mRight]));
    end;
    mNeeded := mWindow.ShowAtStartBox.Left + mWindow.ScaleValue(cCheckBoxWidth) +
      mWindow.Canvas.TextWidth(mWindow.ShowAtStartBox.Caption);
    Assert.IsTrue(mNeeded <= mWindow.ShowAtStartBox.Left + mWindow.ShowAtStartBox.Width,
      Format('Häkchen passt (%d <= %d)', [mNeeded, mWindow.ShowAtStartBox.Left + mWindow.ShowAtStartBox.Width]));
  finally
    mWindow.Free;
    mResults := nil;
  end;
end;

procedure TAtlasSetupWindowTests.NoTextCutAtMinimumWidth;
begin
  AssertTextsFit(TAtlasLanguage.English);
  AssertTextsFit(TAtlasLanguage.German);
end;

/// <summary>Eingabe mit so vielen Projekten, dass die Zeilen auf keinen Bildschirm passen.</summary>
function ManyProjects: TAtlasSetupInput;
const
  cProjects = 400;
var
  mIndex: Integer;
begin
  Result := Input;
  Result.Projects := nil;
  for mIndex := 1 to cProjects do
  begin
    Result.Projects := Result.Projects + ['Projekt' + IntToStr(mIndex)];
  end;
end;

/// <summary>Rollfläche der Zeilen; sie trägt die Knöpfe der Prüfungen.</summary>
function RowsOf(AWindow: TAtlasSetupWindow): TScrollBox;
begin
  Assert.IsTrue(AWindow.FixButtons[4].Parent is TScrollBox, 'Zeilen liegen in einer Rollfläche');
  Result := TScrollBox(AWindow.FixButtons[4].Parent);
end;

procedure TAtlasSetupWindowTests.ManyProjectsStayOnScreen;
var
  mWindow: TAtlasSetupWindow;
begin
  mWindow := TAtlasSetupWindow.CreateSetup(nil, TAtlasColors.Light);
  try
    mWindow.SetResults(TAtlasSetupChecklist.Evaluate(ManyProjects));
    Assert.IsTrue(mWindow.Height <= mWindow.Monitor.WorkareaRect.Height,
      Format('Fenster passt auf den Bildschirm (%d <= %d)', [mWindow.Height, mWindow.Monitor.WorkareaRect.Height]));
    Assert.IsTrue(mWindow.Width <= mWindow.Monitor.WorkareaRect.Width,
      Format('Breite passt auf den Bildschirm (%d <= %d)', [mWindow.Width, mWindow.Monitor.WorkareaRect.Width]));
    Assert.IsTrue(mWindow.CloseButton.Top + mWindow.CloseButton.Height <= mWindow.ClientHeight,
      'Fußzeile im Fenster');
  finally
    mWindow.Free;
  end;
end;

procedure TAtlasSetupWindowTests.ManyProjectsScroll;
var
  mWindow: TAtlasSetupWindow;
  mRows: TScrollBox;
  mPosition: Integer;
  mKey: Word;
begin
  mWindow := TAtlasSetupWindow.CreateSetup(nil, TAtlasColors.Light);
  try
    mWindow.SetResults(TAtlasSetupChecklist.Evaluate(ManyProjects));
    mRows := RowsOf(mWindow);
    mRows.HandleNeeded;
    Assert.IsTrue(mRows.VertScrollBar.Range > mRows.ClientHeight, 'mehr Zeilen als Platz');
    Assert.IsTrue(mWindow.FixButtons[4].Top >= mRows.ClientHeight, 'Error Insight liegt erst unterhalb');
    Assert.IsTrue(mWindow.FixButtons[4].Left + mWindow.FixButtons[4].Width <= mRows.ClientWidth,
      'Knopf neben der Bildlaufleiste');
    mKey := VK_NEXT;
    TAtlasSetupWindowAccess(mWindow).KeyDown(mKey, []);
    Assert.IsTrue(mRows.VertScrollBar.Position > 0, 'Bild ab rollt');
    mKey := VK_PRIOR;
    TAtlasSetupWindowAccess(mWindow).KeyDown(mKey, []);
    Assert.AreEqual(0, mRows.VertScrollBar.Position, 'Bild auf rollt zurück');
    Assert.IsTrue(TAtlasSetupWindowAccess(mWindow).DoMouseWheel([], -WHEEL_DELTA, Point(0, 0)), 'Mausrad');
    Assert.IsTrue(mRows.VertScrollBar.Position > 0, 'Mausrad rollt');
    mRows.VertScrollBar.Position := mRows.VertScrollBar.Range;
    mPosition := mRows.VertScrollBar.Position;
    Assert.IsTrue(mWindow.FixButtons[4].Top + mWindow.FixButtons[4].Height <= mRows.ClientHeight,
      'letzter Knopf erreichbar');
    mWindow.SetResults(TAtlasSetupChecklist.Evaluate(ManyProjects));
    Assert.AreEqual(mPosition, mRows.VertScrollBar.Position, 'neuer Stand behält die Stelle');
    Assert.IsTrue(mWindow.FixButtons[4].Top + mWindow.FixButtons[4].Height <= mRows.ClientHeight,
      'Knopf bleibt nach neuem Stand an seiner Zeile');
  finally
    mWindow.Free;
  end;
end;

/// <summary>Ergebnisse mit Knopf an jeder Prüfung; die letzte auf Wunsch ohne.</summary>
function AllWithFix(const AInput: TAtlasSetupInput; ALastToo: Boolean): TArray<TAtlasSetupResult>;
var
  mIndex: Integer;
begin
  Result := TAtlasSetupChecklist.Evaluate(AInput);
  for mIndex := 0 to High(Result) do
  begin
    Result[mIndex].Fix := TAtlasSetupFix.Explain;
  end;
  if not ALastToo then
  begin
    Result[High(Result)].Fix := TAtlasSetupFix.None;
  end;
end;

procedure TAtlasSetupWindowTests.FewerProjectsAfterScrolling;
var
  mWindow, mFresh: TAtlasSetupWindow;
  mRows: TScrollBox;
  mResults: TArray<TAtlasSetupResult>;
  mIndex: Integer;
begin
  mResults := AllWithFix(Input, True);
  mFresh := nil;
  mWindow := TAtlasSetupWindow.CreateSetup(nil, TAtlasColors.Light);
  try
    mFresh := TAtlasSetupWindow.CreateSetup(nil, TAtlasColors.Light);
    mFresh.SetResults(mResults);
    mWindow.SetResults(AllWithFix(ManyProjects, False));
    mRows := RowsOf(mWindow);
    mRows.HandleNeeded;
    mRows.VertScrollBar.Position := mRows.VertScrollBar.Range;
    Assert.IsTrue(mRows.VertScrollBar.Position > 0, 'nach unten gerollt');
    mWindow.SetResults(mResults);
    Assert.AreEqual(0, mRows.VertScrollBar.Position, 'alles passt, nichts mehr gerollt');
    for mIndex := 0 to High(mResults) do
    begin
      Assert.AreEqual(mFresh.FixButtons[mIndex].Top, mWindow.FixButtons[mIndex].Top,
        'Knopf an seiner Zeile: ' + IntToStr(mIndex));
    end;
  finally
    mFresh.Free;
    mWindow.Free;
  end;
end;

procedure TAtlasSetupWindowTests.FewProjectsNeedNoScrolling;
var
  mWindow: TAtlasSetupWindow;
  mRows: TScrollBox;
begin
  mWindow := TAtlasSetupWindow.CreateSetup(nil, TAtlasColors.Light);
  try
    mWindow.SetResults(TAtlasSetupChecklist.Evaluate(Input));
    mRows := RowsOf(mWindow);
    mRows.HandleNeeded;
    Assert.AreEqual(mRows.Width, mRows.ClientWidth, 'keine Bildlaufleiste');
  finally
    mWindow.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasSetupWindowTests);

end.
