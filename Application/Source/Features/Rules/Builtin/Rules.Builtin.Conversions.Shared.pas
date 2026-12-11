unit Rules.Builtin.Conversions.Shared;

// Gemeinsame Teile der Regeln aus Rules.Builtin.Conversions (#3096).

interface

uses
  System.SysUtils,
  Rules.Contract,
  System.Generics.Collections,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Semantics.OrdinalConstants,
  Atlas.Common.Localization.Texts;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Befundmeldungen in beiden Sprachen (#1458).</summary>
  TConstantsConversionsText = (SignTitle, ComparedUnsigned, MixedUnsigned, ComparedInt64, MixedInt64, Value, CastInt64,
    LossTitle, LikeW1066, LikeW1072, TheValue, MayLose, StringTitle, DeclareString, Truncated, ResourceTooLong,
    SplitLiteral, LiteralTooLong, CastExplicitly, WidenTarget);

const
  cTexts: array[TConstantsConversionsText] of TAtlasText = (
    (De: 'Vorzeichenbehaftet und vorzeichenlos gemischt'; En: 'Signed and unsigned mixed'),
    (De: '%s und %s verglichen: ein negativer Wert in %s wird vorzeichenlos verglichen (wie W1023).';
     En: '%s and %s compared: a negative value in %s is compared as unsigned (like W1023).'),
    (De: '%s und %s gemischt: ein negativer Wert in %s wird vorzeichenlos gerechnet (wie W1073).';
     En: '%s and %s mixed: a negative value in %s is calculated as unsigned (like W1073).'),
    (De: '%s und %s verglichen: beide Operanden werden auf Int64 erweitert (wie W1023).';
     En: '%s and %s compared: both operands are extended to Int64 (like W1023).'),
    (De: '%s und %s gemischt: beide Operanden werden auf Int64 erweitert (wie W1024).';
     En: '%s and %s mixed: both operands are extended to Int64 (like W1024).'),
    (De: 'Wert'; En: 'Value'),
    (De: '%s in Int64 umwandeln'; En: 'Cast %s to Int64'),
    (De: 'Zuweisung mit möglichem Datenverlust'; En: 'Assignment with possible data loss'),
    (De: ' (wie W1066)'; En: ' (like W1066)'),
    (De: ' (wie W1072)'; En: ' (like W1072)'),
    (De: 'Der Wert'; En: 'The value'),
    (De: '%s ist %s; die Zuweisung an %s kann Daten verlieren%s.';
     En: '%s is %s; the assignment to %s can lose data%s.'),
    (De: 'String-Grenze überschritten'; En: 'String limit exceeded'),
    (De: 'Als string deklarieren'; En: 'Declare as string'),
    (De: 'Das Literal hat %d Zeichen und wird auf %d gekürzt (wie W1014).';
     En: 'The literal has %d characters and is truncated to %d (like W1014).'),
    (De: 'Der resourcestring %s hat %d Zeichen; Windows erlaubt höchstens %d (wie E2381).';
     En: 'The resourcestring %s has %d characters; Windows allows at most %d (like E2381).'),
    (De: 'Literal teilen'; En: 'Split literal'),
    (De: 'Das Literal hat %d Zeichen in Anführungszeichen; vor Delphi 12 sind höchstens %d erlaubt (wie E2056).';
     En: 'The literal has %d characters in quotes; before Delphi 12 at most %d are allowed (like E2056).'),
    (De: 'Ausdrücklich in %s umwandeln'; En: 'Cast explicitly to %s'),
    (De: 'Zieltyp auf %s vergrößern'; En: 'Widen the target type to %s'));

{$SCOPEDENUMS OFF}

/// <summary>Legt ANode für die Nachordnung zurück und, wenn AWithOperands, davor seine Operanden.</summary>
procedure PushPostOrder(APending: TStack<TSyntaxPostOrderEntry>; ANode: TSyntaxNode; AWithOperands: Boolean);

implementation

uses
  Rules.Registry,
  Atlas.Common.Index.NameFacts,
  System.StrUtils,
  Rules.Derived,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Documents.FileEncoding,
  Atlas.Common.Index.Contract,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Common.Semantics.ConstantValues,
  Rules.Builtin.Constants.Types,
  Atlas.Common.Findings.Contract;

/// <summary>Legt ANode für die Nachordnung zurück und, wenn AWithOperands, davor seine Operanden.</summary>
procedure PushPostOrder(APending: TStack<TSyntaxPostOrderEntry>; ANode: TSyntaxNode; AWithOperands: Boolean);
var
  mIndex: Integer;
begin
  APending.Push(TSyntaxPostOrderEntry.Create(ANode, True));
  if not AWithOperands then
  begin
    Exit;
  end;
  for mIndex := ANode.ChildCount - 1 downto 0 do
  begin
    APending.Push(TSyntaxPostOrderEntry.Create(ANode[mIndex], False));
  end;
end;

end.
