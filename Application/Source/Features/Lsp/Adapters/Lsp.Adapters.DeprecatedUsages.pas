/// <summary>Befehl atlas.server.deprecatedUsages (#568): Verwendungen veralteter Symbole im ganzen Projekt aus Index
/// und Build-Meldungen, je Symbol gruppiert, für das Fenster „Veraltete Aufrufe“.</summary>
/// <remarks>
/// Befehl atlas.server.deprecatedUsages (#568) über workspace/executeCommand: die Verwendungen veralteter Symbole im
/// ganzen Projekt, je Symbol gruppiert, für das Fenster „Veraltete Aufrufe“ des IDE-Plugins.
///   Argumente [{"files": [Pfad oder URI, …], "messages": [{"code", "file", "line", "column", "message"}, …]}]:
///   die Quelltexte des Projekts und optional die Compilermeldungen des letzten Builds (Zeile und Spalte ab 1).
///   Quellen: die Treffer der Regel deprecated-symbol (W1000, W1001 bei Symbolen, W1006 bei Units) aus dem Index,
///   auch ohne Build, und die Meldungen W1000/W1001/W1006 des Builds, die der Index nicht schon an derselben Zeile
///   hat (Quelle "build"; sie zeigen nur die Stelle, ersetzt wird dort nicht).
///   Antwort {"summary": Text, "files": geprüfte Dateien, "skipped": nicht lesbare Dateien, "groups": [{"symbol",
///   "code", "message", "replacement", "replaceable": true | false, "count", "usages": [{"file", "line", "column",
///   "source": "index" | "build"}], "edit": WorkspaceEdit nur bei "replaceable"}]}, sortiert nach Zahl der
///   Verwendungen (absteigend), dann nach Name.
/// Ein Ersatz gilt nur, wenn jede Verwendung der Gruppe aus dem Index genau eine Korrektur mit demselben Ersatztext
/// hat (Namenswechsel aus dem deprecated-Text der Regel, an der Stelle sichtbar, gleiche Art) und keine Stelle aus
/// dem Build allein stammt; sonst bietet die Gruppe nur Liste und Sprung. Der Server schreibt nichts; das Plugin zeigt
/// die Vorschau und wendet den "edit" an, ein Rückgängig-Schritt je Datei (#397).
/// Die Prüfung je Datei kommt von außen wie bei der Baseline (Tests ohne Platte und Server).</remarks>
unit Lsp.Adapters.DeprecatedUsages;

interface

uses
  System.SysUtils,
  System.JSON,
  Lsp.Contract.Baseline,
  Atlas.Common.JsonRpc.Contract.Commands;

type
  TLspDeprecatedUsages = class(TInterfacedObject, IServerCommandFeature)
  public const
    cCommand = 'atlas.server.deprecatedUsages';
  private
    FCheck: TLspBaselineCheckFunc;
  public
    /// <summary>ACheck prüft eine Datei wie der Editor (Regeltreffer samt Korrekturen).</summary>
    constructor Create(const ACheck: TLspBaselineCheckFunc);
    /// <summary>Meldet den Befehl an; er läuft in der Reihenfolge der Nachrichten.</summary>
    procedure RegisterCommands(const ARegistrar: IServerCommandRegistrar);
    /// <summary>Befehl atlas.server.deprecatedUsages; der Aufrufer übernimmt das Ergebnis. EJsonRpcError
    /// (InvalidParams) ohne Argumente oder ohne Dateien und Meldungen.</summary>
    function Execute(const AArguments: TJSONArray): TJSONValue;
  end;

implementation

uses
  System.Generics.Collections,
  System.Generics.Defaults,
  Atlas.Text.Json,
  Atlas.Text.Lines,
  Atlas.Text.PathKeys,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.JsonRpc.ApplyEdit,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Localization.Texts;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TDeprecatedUsagesText = (BadArguments, Summary);

const
  cTexts: array[TDeprecatedUsagesText] of TAtlasText = (
    (De: 'Argumente: [{"files": [...], "messages": [{"code": "W1000", "file": "...", "line": 12}]}]';
     En: 'Arguments: [{"files": [...], "messages": [{"code": "W1000", "file": "...", "line": 12}]}]'),
    (De: '%d Verwendungen veralteter Symbole in %d Gruppen (%d Dateien geprüft, %d nicht lesbar)';
     En: '%d uses of deprecated symbols in %d groups (%d files checked, %d unreadable)'));

{$SCOPEDENUMS OFF}

const
  cRuleId = 'deprecated-symbol';
  /// <summary>Compilernummern, die „veraltet“ meinen: Symbol deprecated, Symbol library, Unit deprecated.</summary>
  cCodes: array[0..2] of string = ('W1000', 'W1001', 'W1006');

type
  TDeprecatedUsage = record
    FileName: string;
    /// <summary>Ab 1 wie in den Compilermeldungen.</summary>
    Line: Integer;
    Column: Integer;
    FromBuild: Boolean;
    HasEdit: Boolean;
    Edit: TTextEdit;
  end;

  TDeprecatedGroup = class
  public
    Symbol: string;
    Code: string;
    Message: string;
    Replacement: string;
    /// <summary>Ersatz bei mindestens einer Verwendung gesehen.</summary>
    HasReplacement: Boolean;
    /// <summary>Eine Verwendung ohne Ersatz, mit anderem Ersatz oder nur aus dem Build.</summary>
    Unsafe: Boolean;
    Usages: TList<TDeprecatedUsage>;
    constructor Create(const ASymbol, ACode, AMessage: string);
    destructor Destroy; override;
    function Replaceable: Boolean;
  end;

  /// <summary>Sammelt die Verwendungen aller Dateien in Gruppen je Symbol.</summary>
  TDeprecatedCollector = class
  private
    FGroups: TObjectDictionary<string, TDeprecatedGroup>;
    FSeen: TDictionary<string, Boolean>;
    FLines: TDictionary<string, Boolean>;
    function GroupFor(const ASymbol, ACode, AMessage: string): TDeprecatedGroup;
    class function Key(const AFileName: string; ALine, AColumn: Integer): string; static;
    class function LineKey(const AFileName: string; ALine: Integer): string; static;
  public
    constructor Create;
    destructor Destroy; override;
    procedure AddFindings(const AFileName: string; const ACheck: TLspBaselineCheck);
    procedure AddBuildMessage(const AFileName, ACode, AMessage: string; ALine, AColumn: Integer);
    function Sorted: TArray<TDeprecatedGroup>;
    function Total: Integer;
  end;

{ TDeprecatedGroup }

constructor TDeprecatedGroup.Create(const ASymbol, ACode, AMessage: string);
begin
  inherited Create;
  Symbol := ASymbol;
  Code := ACode;
  Message := AMessage;
  Usages := TList<TDeprecatedUsage>.Create;
end;

destructor TDeprecatedGroup.Destroy;
begin
  Usages.Free;
  inherited Destroy;
end;

function TDeprecatedGroup.Replaceable: Boolean;
begin
  Result := HasReplacement and not Unsafe;
end;

/// <summary>Compilernummer am Ende der Meldung der Regel („… (wie W1000).“ bzw. „… (like W1000).“); '' ohne.</summary>
function CodeOfFinding(const AMessage: string): string;
var
  mText: string;
  mSpace: Integer;
begin
  mText := Trim(AMessage);
  while (mText <> '') and CharInSet(mText[Length(mText)], ['.', ')']) do
  begin
    SetLength(mText, Length(mText) - 1);
  end;
  mSpace := Length(mText);
  while (mSpace > 0) and (mText[mSpace] <> ' ') and (mText[mSpace] <> '(') do
  begin
    Dec(mSpace);
  end;
  Result := Copy(mText, mSpace + 1, MaxInt);
end;

function IsDeprecatedCode(const ACode: string): Boolean;
var
  mCode: string;
begin
  Result := False;
  for mCode in cCodes do
  begin
    Result := Result or SameText(mCode, ACode);
  end;
end;

/// <summary>Der erste Name in Hochkommas der Compilermeldung („Symbol 'X' ist veraltet“); sonst die ganze Meldung.
/// </summary>
function SymbolOfMessage(const AMessage: string): string;
var
  mFirst, mLast: Integer;
begin
  Result := Trim(AMessage);
  mFirst := Pos('''', AMessage);
  if mFirst > 0 then
  begin
    mLast := Pos('''', Copy(AMessage, mFirst + 1, MaxInt));
    if mLast > 1 then
    begin
      Result := Copy(AMessage, mFirst + 1, mLast - 1);
    end;
  end;
end;

{ TDeprecatedCollector }

constructor TDeprecatedCollector.Create;
begin
  inherited Create;
  FGroups := TObjectDictionary<string, TDeprecatedGroup>.Create([doOwnsValues]);
  FSeen := TDictionary<string, Boolean>.Create;
  FLines := TDictionary<string, Boolean>.Create;
end;

destructor TDeprecatedCollector.Destroy;
begin
  FLines.Free;
  FSeen.Free;
  FGroups.Free;
  inherited Destroy;
end;

class function TDeprecatedCollector.Key(const AFileName: string; ALine, AColumn: Integer): string;
begin
  Result := TPathKeys.KeyOf(AFileName) + '|' + IntToStr(ALine) + '|' + IntToStr(AColumn);
end;

class function TDeprecatedCollector.LineKey(const AFileName: string; ALine: Integer): string;
begin
  Result := TPathKeys.KeyOf(AFileName) + '|' + IntToStr(ALine);
end;

function TDeprecatedCollector.GroupFor(const ASymbol, ACode, AMessage: string): TDeprecatedGroup;
begin
  if not FGroups.TryGetValue(LowerCase(ASymbol), Result) then
  begin
    Result := TDeprecatedGroup.Create(ASymbol, ACode, AMessage);
    FGroups.Add(LowerCase(ASymbol), Result);
  end;
end;

procedure TDeprecatedCollector.AddFindings(const AFileName: string; const ACheck: TLspBaselineCheck);
var
  mLines: TArray<string>;
  mFinding: TRuleFinding;
  mGroup: TDeprecatedGroup;
  mUsage: TDeprecatedUsage;
  mSymbol, mCode: string;
begin
  mLines := nil;
  for mFinding in ACheck.Findings do
  begin
    mCode := CodeOfFinding(mFinding.Message);
    if (mFinding.RuleId <> cRuleId) or not IsDeprecatedCode(mCode) then
    begin
      Continue;
    end;
    mUsage := Default(TDeprecatedUsage);
    mUsage.FileName := AFileName;
    mUsage.Line := mFinding.Range.StartPos.Line + 1;
    mUsage.Column := mFinding.Range.StartPos.Character + 1;
    // Mehrere Arten (deprecated und library) am selben Namen zählen einmal.
    if FSeen.ContainsKey(Key(AFileName, mUsage.Line, mUsage.Column)) then
    begin
      Continue;
    end;
    FSeen.Add(Key(AFileName, mUsage.Line, mUsage.Column), True);
    FLines.AddOrSetValue(LineKey(AFileName, mUsage.Line), True);
    if mLines = nil then
    begin
      mLines := TTextLines.SplitLines(ACheck.Text);
    end;
    mSymbol := mFinding.Range.TextIn(mLines);
    if mSymbol = '' then
    begin
      mSymbol := SymbolOfMessage(mFinding.Message);
    end;
    mGroup := GroupFor(mSymbol, mCode, mFinding.Message);
    mUsage.HasEdit := (Length(mFinding.Fixes) = 1) and (Length(mFinding.Fixes[0].Edits) = 1) and
      (mFinding.Fixes[0].FileName = '') and (mFinding.Fixes[0].Edits[0].NewText <> '');
    if mUsage.HasEdit then
    begin
      mUsage.Edit := mFinding.Fixes[0].Edits[0];
      mGroup.Unsafe := mGroup.Unsafe or (mGroup.HasReplacement and (mGroup.Replacement <> mUsage.Edit.NewText));
      mGroup.Replacement := mUsage.Edit.NewText;
      mGroup.HasReplacement := True;
    end
    else
    begin
      mGroup.Unsafe := True;
    end;
    mGroup.Usages.Add(mUsage);
  end;
end;

procedure TDeprecatedCollector.AddBuildMessage(const AFileName, ACode, AMessage: string; ALine, AColumn: Integer);
var
  mGroup: TDeprecatedGroup;
  mUsage: TDeprecatedUsage;
begin
  // Der Index kennt die Stelle schon (dieselbe Zeile in derselben Datei): nicht doppelt zählen.
  if not IsDeprecatedCode(ACode) or FLines.ContainsKey(LineKey(AFileName, ALine)) or
    FSeen.ContainsKey(Key(AFileName, ALine, AColumn)) then
  begin
    Exit;
  end;
  FSeen.Add(Key(AFileName, ALine, AColumn), True);
  mGroup := GroupFor(SymbolOfMessage(AMessage), UpperCase(ACode), AMessage);
  mGroup.Unsafe := True;
  mUsage := Default(TDeprecatedUsage);
  mUsage.FileName := AFileName;
  mUsage.Line := ALine;
  mUsage.Column := AColumn;
  mUsage.FromBuild := True;
  mGroup.Usages.Add(mUsage);
end;

function CompareGroups(const ALeft, ARight: TDeprecatedGroup): Integer;
begin
  Result := ARight.Usages.Count - ALeft.Usages.Count;
  if Result = 0 then
  begin
    Result := CompareText(ALeft.Symbol, ARight.Symbol);
  end;
  if Result = 0 then
  begin
    Result := CompareStr(ALeft.Symbol, ARight.Symbol);
  end;
end;

function TDeprecatedCollector.Sorted: TArray<TDeprecatedGroup>;
begin
  Result := FGroups.Values.ToArray;
  TArray.Sort<TDeprecatedGroup>(Result, TComparer<TDeprecatedGroup>.Construct(CompareGroups));
end;

function TDeprecatedCollector.Total: Integer;
var
  mGroup: TDeprecatedGroup;
begin
  Result := 0;
  for mGroup in FGroups.Values do
  begin
    Inc(Result, mGroup.Usages.Count);
  end;
end;

/// <summary>WorkspaceEdit mit den Ersetzungen der Gruppe, je Datei ein Eintrag.</summary>
function EditJson(const AGroup: TDeprecatedGroup): TJSONObject;
var
  mByFile: TDictionary<string, TList<TTextEdit>>;
  mNames: TList<string>;
  mUsage: TDeprecatedUsage;
  mEdits: TList<TTextEdit>;
  mName: string;
  mPart: TJSONObject;
begin
  Result := nil;
  mNames := TList<string>.Create;
  mByFile := TDictionary<string, TList<TTextEdit>>.Create;
  try
    for mUsage in AGroup.Usages do
    begin
      if not mByFile.TryGetValue(mUsage.FileName, mEdits) then
      begin
        mEdits := TList<TTextEdit>.Create;
        mByFile.Add(mUsage.FileName, mEdits);
        mNames.Add(mUsage.FileName);
      end;
      mEdits.Add(mUsage.Edit);
    end;
    for mName in mNames do
    begin
      mPart := TApplyEdit.TextEdits(mName, mByFile[mName].ToArray);
      if Result = nil then
      begin
        Result := mPart;
        Continue;
      end;
      try
        TApplyEdit.MergeChanges(Result, mPart);
      finally
        mPart.Free;
      end;
    end;
  finally
    for mEdits in mByFile.Values do
    begin
      mEdits.Free;
    end;
    mByFile.Free;
    mNames.Free;
  end;
end;

function UsageJson(const AUsage: TDeprecatedUsage): TJSONObject;
const
  cSources: array[Boolean] of string = ('index', 'build');
begin
  Result := TJSONObject.Create;
  Result.AddPair('file', AUsage.FileName);
  Result.AddPair('line', TJSONNumber.Create(AUsage.Line));
  Result.AddPair('column', TJSONNumber.Create(AUsage.Column));
  Result.AddPair('source', cSources[AUsage.FromBuild]);
end;

function GroupJson(const AGroup: TDeprecatedGroup): TJSONObject;
var
  mUsages: TJSONArray;
  mUsage: TDeprecatedUsage;
begin
  Result := TJSONObject.Create;
  Result.AddPair('symbol', AGroup.Symbol);
  Result.AddPair('code', AGroup.Code);
  Result.AddPair('message', AGroup.Message);
  Result.AddPair('replacement', AGroup.Replacement);
  Result.AddPair('replaceable', TJSONBool.Create(AGroup.Replaceable));
  Result.AddPair('count', TJSONNumber.Create(AGroup.Usages.Count));
  mUsages := TJSONArray.Create;
  Result.AddPair('usages', mUsages);
  for mUsage in AGroup.Usages do
  begin
    mUsages.AddElement(UsageJson(mUsage));
  end;
  if AGroup.Replaceable then
  begin
    Result.AddPair('edit', EditJson(AGroup));
  end;
end;

{ TLspDeprecatedUsages }

constructor TLspDeprecatedUsages.Create(const ACheck: TLspBaselineCheckFunc);
begin
  inherited Create;
  FCheck := ACheck;
end;

procedure TLspDeprecatedUsages.RegisterCommands(const ARegistrar: IServerCommandRegistrar);
begin
  ARegistrar.Register(cCommand, Execute);
end;

function ReadFiles(const AOptions: TJSONObject): TArray<string>;
var
  mFile: string;
begin
  Result := nil;
  for mFile in TJsonRead.TrimmedStrings(AOptions.GetValue('files')) do
  begin
    Result := Result + [TDocumentUris.PathOrSelf(mFile)];
  end;
  if Result = nil then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams, cTexts[TDeprecatedUsagesText.BadArguments].Text);
  end;
end;

procedure CollectFiles(const ACheck: TLspBaselineCheckFunc; const ACollector: TDeprecatedCollector; const AFiles: TArray<string>;
  out AChecked, ASkipped: Integer);
var
  mFile: string;
  mCheck: TLspBaselineCheck;
begin
  AChecked := 0;
  ASkipped := 0;
  for mFile in AFiles do
  begin
    if Assigned(ACheck) and ACheck(mFile, mCheck) then
    begin
      Inc(AChecked);
      ACollector.AddFindings(mFile, mCheck);
    end
    else
    begin
      Inc(ASkipped);
    end;
  end;
end;

procedure CollectMessages(const ACollector: TDeprecatedCollector; const AOptions: TJSONObject);
var
  mItem: TJSONValue;
  mMessage: TJSONObject;
begin
  if not (AOptions.GetValue('messages') is TJSONArray) then
  begin
    Exit;
  end;
  for mItem in TJSONArray(AOptions.GetValue('messages')) do
  begin
    if mItem is TJSONObject then
    begin
      mMessage := TJSONObject(mItem);
      ACollector.AddBuildMessage(TDocumentUris.PathOrSelf(TJsonRead.Text(mMessage, 'file')),
        TJsonRead.Text(mMessage, 'code'), TJsonRead.Text(mMessage, 'message'), TJsonRead.Int(mMessage, 'line'),
        TJsonRead.Int(mMessage, 'column'));
    end;
  end;
end;

function BuildAnswer(const ACollector: TDeprecatedCollector; AChecked,
  ASkipped: Integer): TJSONObject;
var
  mGroups: TArray<TDeprecatedGroup>;
  mGroup: TDeprecatedGroup;
  mItems: TJSONArray;
begin
  mGroups := ACollector.Sorted;
  Result := TJSONObject.Create;
  try
    Result.AddPair('summary', cTexts[TDeprecatedUsagesText.Summary].Fmt([ACollector.Total, Length(mGroups), AChecked,
      ASkipped]));
    Result.AddPair('files', TJSONNumber.Create(AChecked));
    Result.AddPair('skipped', TJSONNumber.Create(ASkipped));
    mItems := TJSONArray.Create;
    Result.AddPair('groups', mItems);
    for mGroup in mGroups do
    begin
      mItems.AddElement(GroupJson(mGroup));
    end;
  except
    Result.Free;
    raise;
  end;
end;

function TLspDeprecatedUsages.Execute(const AArguments: TJSONArray): TJSONValue;
var
  mOptions: TJSONObject;
  mFiles: TArray<string>;
  mCollector: TDeprecatedCollector;
  mChecked, mSkipped: Integer;
begin
  if (AArguments = nil) or (AArguments.Count < 1) or not (AArguments.Items[0] is TJSONObject) then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams, cTexts[TDeprecatedUsagesText.BadArguments].Text);
  end;
  mOptions := TJSONObject(AArguments.Items[0]);
  mFiles := ReadFiles(mOptions);
  mCollector := TDeprecatedCollector.Create;
  try
    CollectFiles(FCheck, mCollector, mFiles, mChecked, mSkipped);
    CollectMessages(mCollector, mOptions);
    Result := BuildAnswer(mCollector, mChecked, mSkipped);
  finally
    mCollector.Free;
  end;
end;

initialization
  TAtlasTextTables.Add('Lsp.Adapters.DeprecatedUsages', cTexts);

end.
