/// <summary>Regel sql-select-star: SELECT * im Code.</summary>
/// <remarks>
/// Regel sql-select-star aus Rules.Internals.Builtin.Database (#3096); angemeldet wird sie dort.
/// </remarks>
unit Rules.Internals.Builtin.Database.SqlSelectStar;

interface

uses
  System.SysUtils,
  Rules.Contract,
  Rules.Internals.Registry,
  Rules.Internals.Builtin.Database.Statements;

const
  cSqlSelectStarRuleId = 'sql-select-star';

type
  TSqlStar = Rules.Internals.Builtin.Database.Statements.TSqlStar;
  TSqlSelectStarRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
    /// <summary>Sterne in Spaltenlisten von ASql, auch in Unterabfragen, außer in EXISTS (…). #1 steht für
    /// einen unbekannten Teil. AStrictCase: SELECT nur in Großbuchstaben.</summary>
    class function Stars(const ASql: string; AStrictCase: Boolean): TArray<TSqlStar>; static;
  end;

implementation

uses
  System.StrUtils,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Dfm.Contract,
  Atlas.Common.Dfm.Parser,
  Atlas.Common.Pascal.StringLiterals,
  Rules.Internals.Derived,
  Rules.Internals.Builtin.Database.Sql,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Severity.Contract;

const
  // Feldarten, die nicht aus der Abfrage kommen (TFieldKind).
  cComputedFieldKinds: array[0..3] of string = ('fkCalculated', 'fkLookup', 'fkInternalCalc', 'fkAggregate');

{ TSqlSelectStarRule }
function TSqlSelectStarRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cSqlSelectStarRuleId, TRuleSeverity.Hint, cTexts[TDatabaseText.StarTitle].Text);
end;

class function TSqlSelectStarRule.Stars(const ASql: string; AStrictCase: Boolean): TArray<TSqlStar>;
begin
  Result := SqlStars(ASql, AStrictCase);
end;

/// <summary>Stelle (0-basiert ab Tokenanfang) des Zeichens APlain (1-basiert) im Klartext des einfachen
/// Literals ARaw; -1, wenn ARaw kein einfaches einzeiliges Literal ist.</summary>
function RawLiteralColumn(const ARaw: string; APlain: Integer): Integer;
var
  mIndex, mPlain: Integer;
begin
  Result := -1;
  if (Length(ARaw) < 2) or (ARaw[1] <> '''') or (ARaw[Length(ARaw)] <> '''') or TStringLiterals.IsMultilineToken(ARaw) then
  begin
    Exit;
  end;
  mIndex := 2;
  mPlain := 1;
  while mIndex < Length(ARaw) do
  begin
    if mPlain = APlain then
    begin
      Exit(mIndex - 1);
    end;
    if (ARaw[mIndex] = '''') and (ARaw[mIndex + 1] = '''') then
    begin
      Inc(mIndex, 2);
    end
    else
    begin
      Inc(mIndex);
    end;
    Inc(mPlain);
  end;
end;

/// <summary>FieldName der persistenten Felder von ADataSet, die aus der Abfrage kommen.</summary>
function PersistentFields(ADataSet: TDfmObject): TArray<string>;
var
  mChild: TDfmObject;
  mProp: TDfmProperty;
  mName: string;
  mComputed: Boolean;
begin
  Result := nil;
  for mChild in ADataSet.Children do
  begin
    mName := '';
    mComputed := False;
    for mProp in mChild.Properties do
    begin
      if SameText(mProp.Name, 'FieldName') then
      begin
        mName := AnsiDequotedStr(Trim(mProp.Value), '''');
      end
      else if SameText(mProp.Name, 'FieldKind') and MatchText(Trim(mProp.Value), cComputedFieldKinds) then
      begin
        mComputed := True;
      end;
    end;
    if (mName <> '') and not mComputed then
    begin
      Result := Result + [mName];
    end;
  end;
end;

function StarMessage(const AStar: TSqlStar; const ASuffix: string): string;
begin
  if AStar.Qualifier = '' then
  begin
    Result := cTexts[TDatabaseText.AllColumns].Fmt([ASuffix]);
  end
  else
  begin
    Result := cTexts[TDatabaseText.AllColumnsOf].Fmt([AStar.Qualifier, ASuffix]);
  end;
end;

function SelectStarFinder: TSqlFinder;
begin
  Result :=
    function(const ASql: string; AStrictCase: Boolean; const ASuffix: string): TArray<TSqlHit>
    var
      mStar: TSqlStar;
      mHit: TSqlHit;
    begin
      Result := nil;
      for mStar in TSqlSelectStarRule.Stars(ASql, AStrictCase) do
      begin
        mHit.Offset := mStar.Offset;
        mHit.Message := StarMessage(mStar, ASuffix);
        mHit.Confidence := TRuleConfidence.High;
        Result := Result + [mHit];
      end;
    end;
end;

/// <summary>Spalte (0-basiert ab Tokenanfang) des Sterns von AFound in einem einzeiligen Literal; False, wenn
/// der Stern nicht unmittelbar aus einem Literal kommt.</summary>
function StarColumn(const ATokens: TArray<TPascalToken>; const AFound: TSqlFound; out AToken: TPascalToken;
  out AColumn: Integer): Boolean;
begin
  AColumn := -1;
  Result := AFound.LiteralOffset <> 0;
  if Result then
  begin
    AToken := ATokens[AFound.Token];
    AColumn := RawLiteralColumn(AToken.Text, AFound.LiteralOffset);
    Result := (AColumn >= 0) and (AToken.StartPos.Line = AToken.EndPos.Line) and (AToken.Text[AColumn + 1] = '*');
  end;
end;

/// <summary>Persistente Felder der Datenmenge zum Empfänger AKey (X.SQL) aus der Formulardatei; nil ohne.</summary>
function DataSetFields(ADocument: TDfmDocument; const AKey: string): TArray<string>;
var
  mName: string;
  mDataSet: TDfmObject;
begin
  Result := nil;
  if (ADocument = nil) or (ADocument.Root = nil) or not EndsText('.sql', AKey) then
  begin
    Exit;
  end;
  mName := Copy(AKey, 1, Length(AKey) - Length('.sql'));
  mName := Copy(mName, LastDelimiter('.', mName) + 1, MaxInt);
  mDataSet := ADocument.Root.FindNamed(mName);
  if mDataSet <> nil then
  begin
    Result := PersistentFields(mDataSet);
  end;
end;

/// <summary>„* durch die persistenten Felder ersetzen“: nur der Stern ohne Alias in einem einzeiligen Literal;
/// die Felder kommen aus der Formulardatei.</summary>
function StarFixes(ADocument: TDfmDocument; const ATokens: TArray<TPascalToken>;
  const AFound: TSqlFound): TArray<TRuleFix>;
var
  mFields: TArray<string>;
  mColumn: Integer;
  mToken: TPascalToken;
begin
  Result := nil;
  mFields := DataSetFields(ADocument, AFound.Key);
  if (mFields <> nil) and StarColumn(ATokens, AFound, mToken, mColumn) then
  begin
    Result := [TRuleFix.Create(cTexts[TDatabaseText.ReplaceStar].Text,
      [TTextEdit.Create(TTextRange.Create(mToken.StartPos.Line, mToken.StartPos.Character + mColumn,
      mToken.StartPos.Line, mToken.StartPos.Character + mColumn + 1), string.Join(', ', mFields))])];
  end;
end;

function SelectStarFixer(ADocument: TDfmDocument; const ATokens: TArray<TPascalToken>): TSqlFixer;
begin
  Result :=
    function(const AFound: TSqlFound): TArray<TRuleFix>
    begin
      Result := StarFixes(ADocument, ATokens, AFound);
    end;
end;

procedure TSqlSelectStarRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mDocument: TDfmDocument;
begin
  mDocument := nil;
  if AContext.FormText <> '' then
  begin
    mDocument := TDfmParser.Parse(AContext.FormText);
  end;
  try
    CheckSql(AContext, AReport, SelectStarFinder(), SelectStarFixer(mDocument,
      TRuleDerived.CodeTokens(TRuleDerived.Open(AContext), AContext)));
  finally
    mDocument.Free;
  end;
end;

end.
