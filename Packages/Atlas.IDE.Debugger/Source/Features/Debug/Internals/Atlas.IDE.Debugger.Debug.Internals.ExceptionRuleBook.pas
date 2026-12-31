/// <summary>Die geltenden Exception-Regeln beim Debuggen: persönliche und die der Projektdatei.</summary>
/// <remarks>
/// Exception-Regeln beim Debuggen (#2549 nach Meldung, #838 nach Klasse und Ort):
/// - Persönliche Regeln gelten vor denen des Projekts (.atlas, "exceptionRules"); die erste passende gewinnt.
/// - Regeln mit Meldung wirken mit debug.exceptionMessageRules, die übrigen
///   (und alle des Projekts ohne Meldung) mit debug.exceptionRules.
/// - Treffer je Regel zählt Atlas für die laufende Sitzung.
/// - Die Vorfahren einer Klasse fragt Atlas nur, wenn eine Regel „mit Nachfahren“ sie braucht
///   (Atlas.IDE.Debugger.Debug.Internals.ExceptionAncestors), und merkt sie bis zur nächsten Debug-Sitzung.
/// Ablage, Schalter, Server und Texte kommen über IAtlasExceptionRuleHost. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Debugger.Debug.Internals.ExceptionRuleBook;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.CallStack,
  Atlas.IDE.Debugger.Debug.Contract.Exceptions,
  Atlas.IDE.Debugger.Debug.Internals.ExceptionAncestors;

type
  /// <summary>Setzt IAtlasExceptionRuleBook um.</summary>
  TAtlasExceptionRuleBook = class(TInterfacedObject, IAtlasExceptionRuleBook)
  private
    FHost: IAtlasExceptionRuleHost;
    FHits: TAtlasExceptionRuleHits;
    FAncestors: TAtlasExceptionAncestors;
    /// <summary>Zuletzt gelesener Text aus .atlas und seine Regeln (nicht bei jeder Exception neu parsen).
    /// </summary>
    FProjectText: string;
    FProject: TAtlasExceptionRuleList;
    /// <summary>Vorfahren von AClass, nächster zuerst; gemerkt oder vom Server.</summary>
    function AncestorsOf(const AClass: string): TArray<string>;
  public
    /// <summary>Regeln mit AHost für Ablage, Schalter, Server und Texte.</summary>
    constructor Create(const AHost: IAtlasExceptionRuleHost);
    destructor Destroy; override;
    /// <inheritdoc/>
    function ProjectRules: TAtlasExceptionRuleList;
    /// <inheritdoc/>
    function All: TAtlasExceptionRuleList;
    /// <inheritdoc/>
    function Hits: TAtlasExceptionRuleHits;
    /// <inheritdoc/>
    function Decide(const APersonal: TAtlasExceptionRuleList; const AFacts: TAtlasExceptionFacts;
      out AAction: TAtlasExceptionAction): Boolean;
    /// <inheritdoc/>
    procedure SessionStarted;
    /// <inheritdoc/>
    function AddRule(const ARule: TAtlasExceptionRule): Boolean;
    /// <inheritdoc/>
    procedure RemoveMessageRules(const AClass: string);
    /// <inheritdoc/>
    function IgnoreHere(const AClass: string; const AFrames: TAtlasDebugFrames): Boolean;
    /// <inheritdoc/>
    procedure SaveProject(const ARules: TAtlasExceptionRuleList);
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.Plugin.Files.Contract,
  Atlas.Plugin.Files.TextFile,
  Atlas.Plugin.Settings.TeamFile,
  Atlas.IDE.Debugger.Debug.Internals.ExceptionRules,
  Atlas.IDE.Debugger.Debug.Internals.IgnoreList;

{ TAtlasExceptionRuleBook }

constructor TAtlasExceptionRuleBook.Create(const AHost: IAtlasExceptionRuleHost);
begin
  inherited Create;
  FHost := AHost;
  FAncestors := TAtlasExceptionAncestors.Create;
end;

destructor TAtlasExceptionRuleBook.Destroy;
begin
  FAncestors.Free;
  FHost := nil;
  inherited Destroy;
end;

function TAtlasExceptionRuleBook.AncestorsOf(const AClass: string): TArray<string>;
begin
  if not FAncestors.TryGet(AClass, Result) then
  begin
    Result := FAncestors.Ask(AClass, FHost.ClassQuery);
  end;
end;

procedure TAtlasExceptionRuleBook.SaveProject(const ARules: TAtlasExceptionRuleList);
var
  mFileName: string;
  mContent: TAtlasTextFileContent;
begin
  mFileName := FHost.ProjectFile;
  if mFileName = '' then
  begin
    FHost.SavePersonal(FHost.Personal, FHost.Said(TAtlasExceptionRuleSaid.ProjectOff, []));
    Exit;
  end;
  try
    mContent := Default(TAtlasTextFileContent);
    mContent.Encoding := TAtlasTextEncoding.Utf8;
    if FileExists(mFileName) then
    begin
      mContent := TAtlasTextFile.Load(mFileName);
    end;
    mContent.Text := TAtlasExceptionRules.WithProjectRules(mContent.Text, TAtlasTeamFile.Skeleton, ARules);
    TAtlasTextFile.Save(mFileName, mContent);
  except
    on E: Exception do
    begin
      FHost.SavePersonal(FHost.Personal, FHost.Said(TAtlasExceptionRuleSaid.ProjectFailed, [E.Message]));
      Exit;
    end;
  end;
  FHost.RefreshProject;
  FHost.SavePersonal(FHost.Personal, FHost.Said(TAtlasExceptionRuleSaid.ProjectSaved, [mFileName,
    Length(ARules)]));
end;

function TAtlasExceptionRuleBook.ProjectRules: TAtlasExceptionRuleList;
var
  mText: string;
  mValue: TJSONValue;
begin
  mText := FHost.ProjectText;
  if mText <> FProjectText then
  begin
    FProjectText := mText;
    FProject := nil;
    mValue := nil;
    if mText <> '' then
    begin
      mValue := TJSONObject.ParseJSONValue(mText);
    end;
    try
      FProject := TAtlasExceptionRules.Parse(mValue);
    finally
      mValue.Free;
    end;
  end;
  Result := FProject;
end;

function TAtlasExceptionRuleBook.All: TAtlasExceptionRuleList;
begin
  Result := TAtlasExceptionRules.Combined(FHost.Personal, ProjectRules);
end;

function TAtlasExceptionRuleBook.Hits: TAtlasExceptionRuleHits;
begin
  Result := FHits;
end;

function TAtlasExceptionRuleBook.Decide(const APersonal: TAtlasExceptionRuleList; const AFacts: TAtlasExceptionFacts;
  out AAction: TAtlasExceptionAction): Boolean;
var
  mAll: TAtlasExceptionRuleList;
  mIndex: Integer;
  mKinds: TAtlasExceptionRuleKinds;
  mFacts: TAtlasExceptionFacts;
begin
  AAction := TAtlasExceptionAction.Stop;
  mAll := TAtlasExceptionRules.Combined(APersonal, nil);
  if FHost.PlaceRulesOn then
  begin
    mAll := TAtlasExceptionRules.Combined(APersonal, ProjectRules);
  end;
  mKinds := TAtlasExceptionRules.Kinds(FHost.MessageRulesOn, FHost.PlaceRulesOn);
  mFacts := AFacts;
  if TAtlasExceptionRules.NeedsAncestors(mAll, AFacts.ExceptionClass, mKinds) then
  begin
    mFacts.Ancestors := AncestorsOf(AFacts.ExceptionClass);
  end;
  mIndex := TAtlasExceptionRules.FirstMatch(mAll, mFacts, mKinds);
  Result := mIndex >= 0;
  if Result then
  begin
    AAction := mAll[mIndex].Action;
    FHits.Add(mAll[mIndex].Key);
  end;
end;

procedure TAtlasExceptionRuleBook.SessionStarted;
begin
  FHits.Clear;
  // Klassen können sich seit der letzten Sitzung geändert haben.
  FAncestors.Clear;
end;

function TAtlasExceptionRuleBook.AddRule(const ARule: TAtlasExceptionRule): Boolean;
var
  mRules: TAtlasExceptionRuleList;
begin
  mRules := FHost.Personal;
  Result := TAtlasExceptionRules.Put(mRules, ARule);
  if not Result then
  begin
    Exit;
  end;
  if ARule.HasMessage then
  begin
    FHost.SavePersonal(mRules, FHost.Said(TAtlasExceptionRuleSaid.MessageRule, [ARule.ExceptionClass,
      ARule.Message]));
  end
  else
  begin
    FHost.SavePersonal(mRules, FHost.Said(TAtlasExceptionRuleSaid.PlaceRule, [ARule.ExceptionClass,
      ARule.Location]));
  end;
end;

procedure TAtlasExceptionRuleBook.RemoveMessageRules(const AClass: string);
var
  mList: TAtlasDebugIgnoreList;
begin
  mList := TAtlasDebugIgnoreList.Empty;
  mList.Rules := FHost.Personal;
  if mList.RemoveMessageRules(AClass) > 0 then
  begin
    FHost.SavePersonal(mList.Rules, FHost.Said(TAtlasExceptionRuleSaid.MessageRulesRemoved, [AClass]));
  end;
end;

function TAtlasExceptionRuleBook.IgnoreHere(const AClass: string; const AFrames: TAtlasDebugFrames): Boolean;
var
  mRule: TAtlasExceptionRule;
  mMethod: string;
begin
  mMethod := TAtlasExceptionRules.OwnRoutine(AFrames);
  Result := FHost.PlaceRulesOn and (mMethod <> '') and (Trim(AClass) <> '');
  if not Result then
  begin
    Exit;
  end;
  mRule := TAtlasExceptionRule.Create(AClass, '', TAtlasMessageMatch.Matches, TAtlasExceptionAction.Log);
  mRule.Location := mMethod;
  // Schon so vorhanden zählt auch: Die Stelle ist dann ebenfalls ignoriert.
  AddRule(mRule);
end;

end.
