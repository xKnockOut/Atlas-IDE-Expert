/// <summary>Regel access-after-negative-check: Zugriff im Zweig, der Leere oder fehlenden Schlüssel bewiesen
/// hat.</summary>
/// <remarks>
/// Regel access-after-negative-check (#3387, Gruppe Fehler finden, Fehler): Ein Zweig hat gerade bewiesen, dass die
/// Liste
/// leer oder der Schlüssel nicht vorhanden ist (oder schon da ist, oder dass die Suche nichts fand), und greift
/// trotzdem
/// zu: X[0], X.First, X.Last auf der leeren Liste, D[K] ohne den Schlüssel, D.Add(K, …) mit vorhandenem Schlüssel,
/// X.Delete(X.IndexOf(Y)) und X[X.IndexOf(Y)] nach IndexOf &lt; 0.
///   Die Beweise liefert Rules.Internals.Builtin.Lists.Facts (then-, else-Zweig, hinter einem Zweig mit Exit, Break,
/// Continue
///   oder
///   raise, Rumpf einer while-Schleife, rechter Operand von and und or). Sie halten nur, bis etwas die Liste ändern
///   kann; jeder andere Gebrauch beendet sie. Keine Korrektur; die Meldung nennt die Zeile der Prüfung.
/// </remarks>
unit Rules.Internals.Builtin.Lists.NegativeCheck;

interface

uses
  Rules.Contract,
  Rules.Internals.Registry;

const
  cAccessAfterNegativeCheckRuleId = 'access-after-negative-check';

type
  TAccessAfterNegativeCheckRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

/// <summary>Meldet die Regel in ARegistry an.</summary>
procedure RegisterAccessAfterNegativeCheckRules(const ARegistry: TRuleRegistry);

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Generics.Collections,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Severity.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Localization.Texts,
  Rules.Internals.Builtin.Lists.Facts,
  Rules.Internals.Builtin.Lists.Shared,
  Rules.Internals.Trees;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Befundmeldungen in beiden Sprachen.</summary>
  TNegativeCheckText = (Title, EmptyAccess, AbsentKey, PresentKey, NoIndex, RaisesStrings, RaisesItems, RaisesArray);

const
  cTexts: array[TNegativeCheckText] of TAtlasText = (
    (De: 'Zugriff im Zweig, der Leere oder fehlenden Schlüssel bewiesen hat';
     En: 'Access in the branch that proved emptiness or a missing key'),
    (De: '%s greift in dem Zweig zu, in dem %s gilt (Zeile %d). Löst %s aus.';
     En: '%s is accessed in the branch where %s (line %d). Raises %s.'),
    (De: '%s liest einen Schlüssel, der in dem Zweig fehlt, in dem %s gilt (Zeile %d). Löst EListError ' +
      '(Schlüssel nicht gefunden) aus.';
     En: '%s reads a key that is missing in the branch where %s (line %d). Raises EListError (key not found).'),
    (De: '%s fügt einen Schlüssel hinzu, der in dem Zweig schon da ist, in dem %s gilt (Zeile %d). Löst EListError ' +
      '(doppelter Schlüssel) aus.';
     En: '%s adds a key that already exists in the branch where %s (line %d). Raises EListError (duplicate key).'),
    (De: '%s nimmt den Index -1 in dem Zweig, in dem %s gilt (Zeile %d). Löst %s aus.';
     En: '%s uses the index -1 in the branch where %s (line %d). Raises %s.'),
    (De: 'EStringListError'; En: 'EStringListError'),
    (De: 'EListError (bei generischen Listen EArgumentOutOfRangeException)';
     En: 'EListError (EArgumentOutOfRangeException for generic lists)'),
    (De: 'ERangeError (mit {$R+}, sonst liest der Zugriff fremden Speicher)';
     En: 'ERangeError (with {$R+}, otherwise the access reads foreign memory)'));

{$SCOPEDENUMS OFF}

type
  /// <summary>Eine Prüfung einer Datei.</summary>
  TNegativeCheck = class(TFactRun)
  private
    /// <summary>Anfang der schon gemeldeten Zugriffe: Zwei Beweise für dieselbe Stelle melden einmal.</summary>
    FReported: TList<Integer>;
    function RaisesText(AKind: TListKind): string;
    function BreachText(const AFact: TFact; AAccess: TSyntaxNode): string;
  protected
    procedure Breach(const AFact: TFact; AAccess: TSyntaxNode); override;
  public
    constructor Create(const AContext: TRuleContext; const AReport: IRuleReport);
    destructor Destroy; override;
  end;

{ TNegativeCheck }

constructor TNegativeCheck.Create(const AContext: TRuleContext; const AReport: IRuleReport);
begin
  inherited Create(AContext, AReport);
  FReported := TList<Integer>.Create;
end;

destructor TNegativeCheck.Destroy;
begin
  FReported.Free;
  inherited Destroy;
end;

function TNegativeCheck.RaisesText(AKind: TListKind): string;
begin
  case AKind of
    TListKind.Strings:
      Result := cTexts[TNegativeCheckText.RaisesStrings].Text;
    TListKind.DynArray:
      Result := cTexts[TNegativeCheckText.RaisesArray].Text;
  else
    Result := cTexts[TNegativeCheckText.RaisesItems].Text;
  end;
end;

function TNegativeCheck.BreachText(const AFact: TFact; AAccess: TSyntaxNode): string;
var
  mText: string;
begin
  mText := FScope.Text(AAccess);
  case AFact.Kind of
    TFactKind.Absent:
      Result := cTexts[TNegativeCheckText.AbsentKey].Fmt([mText, AFact.Condition, AFact.Line + 1]);
    TFactKind.Present:
      Result := cTexts[TNegativeCheckText.PresentKey].Fmt([mText, AFact.Condition, AFact.Line + 1]);
    TFactKind.NoIndex:
      Result := cTexts[TNegativeCheckText.NoIndex].Fmt([mText, AFact.Condition, AFact.Line + 1,
        RaisesText(AFact.ListKind)]);
  else
    Result := cTexts[TNegativeCheckText.EmptyAccess].Fmt([mText, AFact.Condition, AFact.Line + 1,
      RaisesText(AFact.ListKind)]);
  end;
end;

procedure TNegativeCheck.Breach(const AFact: TFact; AAccess: TSyntaxNode);
begin
  if FReported.Contains(AAccess.StartOffset) then
  begin
    Exit;
  end;
  FReported.Add(AAccess.StartOffset);
  FReport.Add(TTextRange.Create(AAccess.StartPos, AAccess.EndPos), BreachText(AFact, AAccess), TRuleConfidence.High,
    []);
end;

{ TAccessAfterNegativeCheckRule }

function TAccessAfterNegativeCheckRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cAccessAfterNegativeCheckRuleId, TRuleSeverity.Error,
    cTexts[TNegativeCheckText.Title].Text);
end;

procedure TAccessAfterNegativeCheckRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mCheck: TNegativeCheck;
begin
  if (AContext.Tree = nil) or (AContext.Tree.Root = nil) or not (ContainsText(AContext.Text, 'Count') or
    ContainsText(AContext.Text, 'Length') or ContainsText(AContext.Text, 'ContainsKey') or
    ContainsText(AContext.Text, 'TryGetValue') or ContainsText(AContext.Text, 'IndexOf') or
    ContainsText(AContext.Text, 'IsEmpty') or ContainsText(AContext.Text, 'nil')) then
  begin
    Exit;
  end;
  mCheck := TNegativeCheck.Create(AContext, AReport);
  try
    mCheck.Run;
  finally
    mCheck.Free;
  end;
end;

procedure RegisterAccessAfterNegativeCheckRules(const ARegistry: TRuleRegistry);
begin
  ARegistry.Register(TAccessAfterNegativeCheckRule.Create);
end;

initialization
  TAtlasTextTables.Add('Rules.Internals.Builtin.Lists.NegativeCheck', cTexts);

end.
