/// <summary>Anbieter von IRuleWorkspacePreview: Probelauf einer Regel unter einem überlagerten Eintrag der
/// Einstellungen.</summary>
/// <remarks>
/// Anbieter von IRuleWorkspacePreview (Rules.Contract.Api): Probelauf einer einzelnen Regel unter einem überlagerten
/// Eintrag der Einstellungen (#2602). Umfeld und Text je Datei wie bei der Prüfung im Editor (TRuleContextProvider,
/// offene Dokumente vor der Platte); die Regel läuft allein, einmal unter den bisherigen Einstellungen des Umfelds und
/// einmal unter denen mit dem Eintrag (Rules.Internals.RuleOverlay). Nichts wird geschrieben, die
/// Einstellungen des Umfelds bleiben unberührt (der Anbieter arbeitet auf einer Kopie des Umfelds).
/// Gezählt wird ohne die Baseline abzuziehen (#97); InBaseline nennt, wie viele davon die Prüfung nicht meldet.
/// Sicher korrigierbar heißt wie bei der Sammelkorrektur: Katalogfeld safeFix, eine sichere Korrektur und Konfidenz ab
/// fix.minConfidence der Datei.
/// </remarks>
unit Rules.Providers.RulePreview;

interface

uses
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Findings.Contract,
  Rules.Contract.CheckContext,
  Rules.Contract.Api;

type
  TRulePreviewProvider = class(TInterfacedObject, IRuleWorkspacePreview)
  private type
    /// <summary>Eine Datei bereit zum Probelauf: Text und das Umfeld mit nur der Regel, einmal mit den bisherigen
    /// und einmal mit den überlagerten Einstellungen.</summary>
    TPrepared = record
      FileName: string;
      Text: string;
      Original: TRuleCheckContext;
      Overlaid: TRuleCheckContext;
    end;
  private
    FContexts: TRuleContextProvider;
    FRead: TDocumentReadText;
    /// <summary>Bereitet AFileName vor. False mit AError bei unbekannter Regel oder unbrauchbarem Eintrag; True mit
    /// AReady = False ohne Text oder Umfeld.</summary>
    function Prepare(const AFileName, ARuleId, AEntryJson: string; out APrepared: TPrepared; out AReady: Boolean;
      out AError: string): Boolean;
    /// <summary>Anzahl der Befunde in AFindings, die die Sammelkorrektur unter ASettings sicher beheben
    /// könnte.</summary>
    function CountFixable(const AFindings: TArray<TRuleFinding>; const ASettings: TServerSettings): Integer;
  public
    /// <summary>AContexts gibt das Umfeld je Datei (URI), ARead den Text (Editor vor Platte).</summary>
    constructor Create(const AContexts: TRuleContextProvider; const ARead: TDocumentReadText);
    /// <inheritdoc/>
    function Preview(const AFileName, ARuleId, AEntryJson: string; out AFile: TRulePreviewFile;
      out AError: string): Boolean;
    /// <inheritdoc/>
    function Findings(const AFileName, ARuleId, AEntryJson: string; out AResult: TRuleOverlayFindings;
      out AError: string): Boolean;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Configuration.RuleAliases,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Findings.Contract.Baseline,
  Atlas.Common.Findings.BulkFix,
  Atlas.Common.Findings.Contract.Scopes,
  Atlas.Common.Findings.Scopes,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TreeCache,
  Rules.Internals.RuleOverlay,
  Atlas.Common.Localization.Texts,
  Atlas.Text.DUnitX.UnitNames,
  Rules.Internals.Catalog,
  Rules.Contract,
  Atlas.Common.Testing.TestUnits.Settings,
  Rules.Internals.CheckContext;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TPreviewText = (UnknownRule);

const
  cTexts: array[TPreviewText] of TAtlasText = (
    (De: 'Unbekannte Regel "%s"'; En: 'Unknown rule "%s"'));

{$SCOPEDENUMS OFF}

/// <summary>Die Regel ARuleId unter AContext.Rules; nil, wenn es sie nicht gibt.</summary>
function RuleOf(const ARules: TArray<IRule>; const ARuleId: string): IRule;
var
  mRule: IRule;
begin
  Result := nil;
  for mRule in ARules do
  begin
    if SameText(mRule.Descriptor.Id, ARuleId) then
    begin
      Exit(mRule);
    end;
  end;
end;

/// <summary>Umfeld, das nur die Regel ARule unter ASettings prüft: ohne Zwischenstand und ohne gemeinsamen Speicher,
/// damit der Probelauf weder den Editor noch andere Läufe stört.</summary>
function ContextFor(const AContext: TRuleCheckContext; const ARule: IRule;
  const ASettings: TServerSettings): TRuleCheckContext;
begin
  Result := AContext;
  Result.Rules := [ARule];
  Result.Settings := ASettings;
  Result.Interim := nil;
  Result.Memo := nil;
end;

/// <summary>Ist AFileName eine Testunit nach dem Muster testUnits.pattern?</summary>
function IsTestUnit(const AFileName: string; const ASettings: TServerSettings): Boolean;
var
  mTested: string;
begin
  Result := TTestUnitNames.TestedUnitName(ChangeFileExt(ExtractFileName(AFileName), ''),
    TTestUnitSettings.From(ASettings).Pattern, mTested);
end;

{ TRulePreviewProvider }

constructor TRulePreviewProvider.Create(const AContexts: TRuleContextProvider; const ARead: TDocumentReadText);
begin
  inherited Create;
  FContexts := AContexts;
  FRead := ARead;
end;

function TRulePreviewProvider.Prepare(const AFileName, ARuleId, AEntryJson: string; out APrepared: TPrepared;
  out AReady: Boolean; out AError: string): Boolean;
var
  mContext: TRuleCheckContext;
  mRule: IRule;
  mOverlaid: TServerSettings;
  mRuleId: string;
begin
  APrepared := Default(TPrepared);
  AReady := False;
  AError := '';
  if not (Assigned(FRead) and FRead(AFileName, APrepared.Text) and
    TRuleContexts.Lookup(FContexts, TDocumentUris.FromPath(AFileName), mContext)) then
  begin
    Exit(True);
  end;
  mRuleId := TRuleIdAliases.Current(Trim(ARuleId));
  mRule := RuleOf(mContext.Rules, mRuleId);
  if mRule = nil then
  begin
    AError := cTexts[TPreviewText.UnknownRule].Fmt([ARuleId]);
    Exit(False);
  end;
  if not TRuleOverlay.Apply(mContext.Settings, mRuleId, AEntryJson, mOverlaid, AError) then
  begin
    Exit(False);
  end;
  APrepared.FileName := AFileName;
  APrepared.Original := ContextFor(mContext, mRule, mContext.Settings);
  APrepared.Overlaid := ContextFor(mContext, mRule, mOverlaid);
  AReady := True;
  Result := True;
end;

function TRulePreviewProvider.CountFixable(const AFindings: TArray<TRuleFinding>;
  const ASettings: TServerSettings): Integer;
var
  mFinding: TRuleFinding;
  mEntry: TRuleCatalogEntry;
  mOptions: TBulkFixOptions;
  mFix: TRuleFix;
  mSkip: TBulkFixSkip;
begin
  Result := 0;
  if Length(AFindings) = 0 then
  begin
    Exit;
  end;
  // Nur Regeln mit safeFix im Katalog: SafeFixOf prüft die Kennung gegen diese Liste.
  if not (TRuleCatalog.Shared.TryFind(AFindings[0].RuleId, mEntry) and mEntry.SafeFix) then
  begin
    Exit;
  end;
  mOptions := TBulkFixOptions.Create([LowerCase(mEntry.Id)], ASettings.FixMinConfidence, [LowerCase(mEntry.Id)]);
  for mFinding in AFindings do
  begin
    if TBulkFix.SafeFixOf(mFinding, mOptions, mFix, mSkip) then
    begin
      Inc(Result);
    end;
  end;
end;

function TRulePreviewProvider.Preview(const AFileName, ARuleId, AEntryJson: string; out AFile: TRulePreviewFile;
  out AError: string): Boolean;
var
  mPrepared: TPrepared;
  mReady: Boolean;
  mTree: TSyntaxTree;
  mBefore, mAfter: TArray<TRuleFinding>;
  mScopes: TFindingScopes;
  mMark: TBaselineMark;
  mFinding: TRuleFinding;
  mSample: TRulePreviewSample;
begin
  AFile := Default(TRulePreviewFile);
  Result := Prepare(AFileName, ARuleId, AEntryJson, mPrepared, mReady, AError);
  if not (Result and mReady) then
  begin
    Exit;
  end;
  mTree := TSyntaxTreeCache.ParseFile(AFileName, mPrepared.Text, mPrepared.Original.Services.SourceOf);
  try
    mBefore := mPrepared.Original.Findings(mPrepared.Text, mTree);
    mAfter := mPrepared.Overlaid.Findings(mPrepared.Text, mTree);
    mScopes := TFindingScopeReader.FromTree(mTree);
  finally
    mTree.Free;
  end;
  AFile.Checked := True;
  AFile.Before := Length(mBefore);
  AFile.After := Length(mAfter);
  AFile.Fixable := CountFixable(mAfter, mPrepared.Overlaid.Settings);
  if IsTestUnit(AFileName, mPrepared.Overlaid.Settings) then
  begin
    AFile.InTests := Length(mAfter);
  end;
  if (mPrepared.Overlaid.Baseline <> nil) and (Length(mAfter) > 0) then
  begin
    for mMark in mPrepared.Overlaid.Baseline.Classify(mPrepared.Overlaid.RelativePath, mPrepared.Text, mScopes,
      mAfter) do
    begin
      if mMark.State = TBaselineState.Unchanged then
      begin
        Inc(AFile.InBaseline);
      end;
    end;
  end;
  for mFinding in mAfter do
  begin
    if Length(AFile.Samples) = TRulePreviewFile.cMaxSamples then
    begin
      Break;
    end;
    mSample.FileName := AFileName;
    mSample.RelativePath := mPrepared.Overlaid.RelativePath;
    mSample.Range := mFinding.Range;
    mSample.Message := mFinding.Message;
    AFile.Samples := AFile.Samples + [mSample];
  end;
end;

function TRulePreviewProvider.Findings(const AFileName, ARuleId, AEntryJson: string;
  out AResult: TRuleOverlayFindings; out AError: string): Boolean;
var
  mPrepared: TPrepared;
  mReady: Boolean;
  mTree: TSyntaxTree;
begin
  AResult := Default(TRuleOverlayFindings);
  Result := Prepare(AFileName, ARuleId, AEntryJson, mPrepared, mReady, AError);
  if not (Result and mReady) then
  begin
    Exit;
  end;
  mTree := TSyntaxTreeCache.ParseFile(AFileName, mPrepared.Text, mPrepared.Original.Services.SourceOf);
  try
    AResult.Findings := mPrepared.Overlaid.Findings(mPrepared.Text, mTree);
  finally
    mTree.Free;
  end;
  AResult.Checked := True;
  AResult.RelativePath := mPrepared.Overlaid.RelativePath;
  AResult.Text := mPrepared.Text;
end;

initialization
  TAtlasTextTables.Add('Rules.Providers.RulePreview', cTexts);

end.
