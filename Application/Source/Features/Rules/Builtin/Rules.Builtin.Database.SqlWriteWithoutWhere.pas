unit Rules.Builtin.Database.SqlWriteWithoutWhere;

// Regel sql-write-without-where aus Rules.Builtin.Database (#3096); angemeldet wird sie dort.

interface

uses
  System.SysUtils,
  Rules.Contract,
  Rules.Registry,
  Rules.Builtin.Database.Statements,
  System.Generics.Collections,
  Atlas.Common.Findings.Contract;

const
  cSqlWriteWithoutWhereRuleId = 'sql-write-without-where';

type
  TSqlWrite = Rules.Builtin.Database.Statements.TSqlWrite;
  TSqlWriteWithoutWhereRule = class(TInterfacedObject, IRule)
  public
    function Descriptor: TRuleDescriptor;
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
    /// <summary>UPDATE- und DELETE-Anweisungen in ASql ohne WHERE, JOIN, TOP, LIMIT und ROWS auf oberster
    /// Ebene. #1 steht für einen unbekannten Teil. AStrictCase: Schlüsselwort nur in Großbuchstaben.</summary>
    class function Writes(const ASql: string; AStrictCase: Boolean): TArray<TSqlWrite>; static;
    /// <summary>Steht ATable (mit oder ohne Schema, Anführungszeichen und eckige Klammern) in AAllowed?</summary>
    class function Allowed(const ATable: string; const AAllowed: TArray<string>): Boolean; static;
  end;

implementation

uses
  System.StrUtils,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Dfm.Contract,
  Atlas.Common.Pascal.TokenCursor,
  Rules.Derived,
  Atlas.Common.Configuration.RuleOptions,
  Atlas.Common.Localization.Texts,
  Rules.Builtin.Database.Sql;

const
  cQuoteChars: array[0..3] of string = ('"', '[', ']', '`');

function WriteMessage(const AWrite: TSqlWrite; const ASuffix: string): string;
var
  mTable: string;
begin
  if AWrite.Table = '' then
  begin
    mTable := cTexts[TDatabaseText.OfTable].Text;
  end
  else
  begin
    mTable := cTexts[TDatabaseText.OfNamedTable].Fmt([AWrite.Table]);
  end;
  if AWrite.Kind = 'DELETE' then
  begin
    Result := cTexts[TDatabaseText.DeleteAll].Fmt([mTable, ASuffix]);
  end
  else
  begin
    Result := cTexts[TDatabaseText.UpdateAll].Fmt([mTable, ASuffix]);
  end;
end;

function WriteConfidence(const AWrite: TSqlWrite): TRuleConfidence;
begin
  if AWrite.Table = '' then
  begin
    Result := TRuleConfidence.Medium;
  end
  else
  begin
    Result := TRuleConfidence.High;
  end;
end;

{ TSqlWriteWithoutWhereRule }
function TSqlWriteWithoutWhereRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cSqlWriteWithoutWhereRuleId, TRuleSeverity.Warning,
    cTexts[TDatabaseText.WhereTitle].Text);
end;

class function TSqlWriteWithoutWhereRule.Writes(const ASql: string; AStrictCase: Boolean): TArray<TSqlWrite>;
begin
  Result := SqlWrites(ASql, AStrictCase);
end;

class function TSqlWriteWithoutWhereRule.Allowed(const ATable: string; const AAllowed: TArray<string>): Boolean;
var
  mName, mLast, mItem: string;
begin
  mName := ATable;
  for mItem in cQuoteChars do
  begin
    mName := StringReplace(mName, mItem, '', [rfReplaceAll]);
  end;
  mLast := Copy(mName, LastDelimiter('.', mName) + 1, MaxInt);
  for mItem in AAllowed do
  begin
    if SameText(mItem, mName) or SameText(mItem, mLast) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

procedure TSqlWriteWithoutWhereRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mAllowed: TArray<string>;
  mFinder: TSqlFinder;
begin
  mAllowed := TRuleOptions.Strings(AContext.Options, 'allowTables', nil);
  mFinder :=
    function(const ASql: string; AStrictCase: Boolean; const ASuffix: string): TArray<TSqlHit>
    var
      Write: TSqlWrite;
      Hit: TSqlHit;
    begin
      Result := nil;
      for Write in TSqlWriteWithoutWhereRule.Writes(ASql, AStrictCase) do
      begin
        if (Write.Table <> '') and TSqlWriteWithoutWhereRule.Allowed(Write.Table, mAllowed) then
        begin
          Continue;
        end;
        Hit.Offset := Write.Offset;
        Hit.Message := WriteMessage(Write, ASuffix);
        Hit.Confidence := WriteConfidence(Write);
        Result := Result + [Hit];
      end;
    end;
  CheckSql(AContext, AReport, mFinder, nil);
end;

end.
