/// <summary>Regel index-beyond-known-count: Index hinter der bekannten Anzahl einer Liste.</summary>
/// <remarks>
/// Regel index-beyond-known-count (#3385, Gruppe Fehler finden, Fehler): Eine Liste oder ein Array wird im selben Block
/// erzeugt und gezielt befüllt, danach greift ein konstanter Index hinter das Ende (oder irgendein Index, First oder
/// Last
/// auf die sicher leere Liste). Zur Laufzeit folgt EStringListError bzw. EListError, bei dynamischen Arrays mit {$R+}
/// ERangeError, ohne Bereichsprüfung ein Zugriff auf fremden Speicher.
///   Die Zählung läuft nur über ein gerades Stück Code (Rules.Internals.Builtin.Lists.Shared): Start
/// TStringList.Create,
///   TList&lt;T>.Create und verwandte ohne Elemente (0), SetLength(A, N) mit Konstante, A := [..],
///   TArray&lt;T>.Create(..);
///   Add, Append und AddObject zählen +1. Jeder andere Gebrauch beendet die Zählung. Keine Korrektur: Es ist unklar, ob
///   der Index oder ein Add fehlt.
/// </remarks>
unit Rules.Internals.Builtin.Lists.BeyondKnownCount;

interface

uses
  Rules.Contract,
  Rules.Internals.Registry;

const
  cIndexBeyondKnownCountRuleId = 'index-beyond-known-count';

type
  TIndexBeyondKnownCountRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

/// <summary>Meldet die Regel in ARegistry an.</summary>
procedure RegisterIndexBeyondKnownCountRules(const ARegistry: TRuleRegistry);

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Severity.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.SyntaxNodes,
  Atlas.Common.Localization.Texts,
  Rules.Internals.Builtin.Lists.Shared,
  Rules.Internals.Trees;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Befundmeldungen in beiden Sprachen.</summary>
  TBeyondCountText = (Title, Beyond, Empty, ItemOne, ItemMany, LineOne, LineMany, RaisesStrings, RaisesItems,
    RaisesArray);

const
  cTexts: array[TBeyondCountText] of TAtlasText = (
    (De: 'Index hinter der bekannten Anzahl einer Liste'; En: 'Index beyond the known count of a list'),
    (De: 'Index %d liegt außerhalb: %s hat hier genau %s (%s). Löst %s aus.';
     En: 'Index %d is out of range: %s has exactly %s here (%s). Raises %s.'),
    (De: '%s greift zu, aber %s ist hier leer (%s). Löst %s aus.';
     En: '%s is accessed here, but %s is empty (%s). Raises %s.'),
    (De: '%d Eintrag'; En: '%d item'),
    (De: '%d Einträge'; En: '%d items'),
    (De: 'Zeile %d'; En: 'line %d'),
    (De: 'Zeilen %d–%d'; En: 'lines %d–%d'),
    (De: 'EStringListError'; En: 'EStringListError'),
    (De: 'EListError (bei generischen Listen EArgumentOutOfRangeException)';
     En: 'EListError (EArgumentOutOfRangeException for generic lists)'),
    (De: 'ERangeError (mit {$R+}, sonst liest der Zugriff fremden Speicher)';
     En: 'ERangeError (with {$R+}, otherwise the access reads foreign memory)'));

{$SCOPEDENUMS OFF}

type
  /// <summary>Eine Prüfung einer Datei.</summary>
  TBeyondCountCheck = class(TListRun)
  private
    function CountText(ACount: Integer): string;
    function LinesText(const AKnown: TKnownCount): string;
    function RaisesText(AKind: TListKind): string;
    function BreachText(const ABreach: TListBreach): string;
    function Handler: TListBreachEvent;
  public
    procedure Run;
  end;

function TBeyondCountCheck.CountText(ACount: Integer): string;
begin
  if ACount = 1 then
  begin
    Result := cTexts[TBeyondCountText.ItemOne].Fmt([ACount]);
  end
  else
  begin
    Result := cTexts[TBeyondCountText.ItemMany].Fmt([ACount]);
  end;
end;

/// <summary>Zeilen (1-basiert) der Anweisungen, die die Anzahl bestimmen.</summary>
function TBeyondCountCheck.LinesText(const AKnown: TKnownCount): string;
begin
  if AKnown.FromLine = AKnown.ToLine then
  begin
    Result := cTexts[TBeyondCountText.LineOne].Fmt([AKnown.FromLine + 1]);
  end
  else
  begin
    Result := cTexts[TBeyondCountText.LineMany].Fmt([AKnown.FromLine + 1, AKnown.ToLine + 1]);
  end;
end;

function TBeyondCountCheck.RaisesText(AKind: TListKind): string;
begin
  case AKind of
    TListKind.Strings:
      Result := cTexts[TBeyondCountText.RaisesStrings].Text;
    TListKind.DynArray:
      Result := cTexts[TBeyondCountText.RaisesArray].Text;
  else
    Result := cTexts[TBeyondCountText.RaisesItems].Text;
  end;
end;

function TBeyondCountCheck.BreachText(const ABreach: TListBreach): string;
begin
  if ABreach.HasIndex then
  begin
    Result := cTexts[TBeyondCountText.Beyond].Fmt([Integer(ABreach.Index), ABreach.Subject,
      CountText(ABreach.Known.Count), LinesText(ABreach.Known), RaisesText(ABreach.Kind)]);
  end
  else
  begin
    Result := cTexts[TBeyondCountText.Empty].Fmt([FScope.Text(ABreach.Access.Node), ABreach.Subject,
      LinesText(ABreach.Known), RaisesText(ABreach.Kind)]);
  end;
end;

/// <summary>Eigene Routine: Die Methodenreferenz fängt nur Self ein.</summary>
function TBeyondCountCheck.Handler: TListBreachEvent;
begin
  Result :=
    procedure(const ABreach: TListBreach)
    begin
      FReport.Add(TTextRange.Create(ABreach.Access.Node.StartPos, ABreach.Access.Node.EndPos), BreachText(ABreach),
        TRuleConfidence.High, []);
    end;
end;

procedure TBeyondCountCheck.Run;
var
  mHandler: TListBreachEvent;
  mStatement: TSyntaxNode;
begin
  mHandler := Handler();
  for mStatement in TSyntaxNodes.OfKinds(FContext.Tree.Root, [TSyntaxKind.AssignStatement,
    TSyntaxKind.CallStatement]) do
  begin
    TrackCreation(mStatement, mHandler);
  end;
end;

{ TIndexBeyondKnownCountRule }

function TIndexBeyondKnownCountRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cIndexBeyondKnownCountRuleId, TRuleSeverity.Error,
    cTexts[TBeyondCountText.Title].Text);
end;

procedure TIndexBeyondKnownCountRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mCheck: TBeyondCountCheck;
begin
  if (AContext.Tree = nil) or (AContext.Tree.Root = nil) or not (ContainsText(AContext.Text, '.Create') or
    ContainsText(AContext.Text, 'SetLength') or ContainsText(AContext.Text, ':= [')) then
  begin
    Exit;
  end;
  mCheck := TBeyondCountCheck.Create(AContext, AReport);
  try
    mCheck.Run;
  finally
    mCheck.Free;
  end;
end;

procedure RegisterIndexBeyondKnownCountRules(const ARegistry: TRuleRegistry);
begin
  ARegistry.Register(TIndexBeyondKnownCountRule.Create);
end;

initialization
  TAtlasTextTables.Add('Rules.Internals.Builtin.Lists.BeyondKnownCount', cTexts);

end.
