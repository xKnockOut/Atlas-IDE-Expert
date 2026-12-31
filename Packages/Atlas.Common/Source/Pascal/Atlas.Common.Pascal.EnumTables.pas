/// <summary>Bringt die Namenstabelle eines Aufzählungstyps mit dessen Elementen in Einklang.</summary>
/// <remarks>
/// Aufzählung mit Namenstabelle (#667), für die Prüfregel zu typisierten Konstanten und für „Tabellen nachziehen“:
///   - Repair bringt einen Klammerwert auf die Elemente des Typs. Welcher
///     Eintrag zu welchem Element gehört, verraten Texte (gleich dem
///     Elementnamen oder seinem Text), Bezeichner (@SOrderStatePaid) und
///     Kommentare mit dem Elementnamen ({osPaid}, // osPaid); dazwischen zählt
///     die Reihenfolge. Fehlende Einträge kommen an ihre Stelle, überzählige
///     fallen weg; reicht das nicht für eine sichere Stelle, ist das Ergebnis
///     als geschätzt markiert.
///   - Neue Einträge: bei Strings der Text aus dem Namen, bei resourcestring-
///     Tabellen ein neuer resourcestring, sonst der Standardwert des
///     Elementtyps bzw. eine Kopie des Nachbarn, jeweils mit {TODO Element}.
///
/// Teile: Repair in Atlas.Common.Pascal.EnumTables.Repair, Gemeinsames (Typen der Reparatur, Texte und Namen)
/// in Atlas.Common.Pascal.EnumTables.Shared. Neue Tabellen legt Lsp an (Lsp.Internals.EnumTables.Creation).</remarks>
unit Atlas.Common.Pascal.EnumTables;

interface

uses
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.EnumTables.Shared;

type
  // Weiterleitungen, damit Aufrufer die Typen weiter aus der Fassade beziehen.
  TEnumTableElement = Atlas.Common.Pascal.EnumTables.Shared.TEnumTableElement;
  TEnumTableValues = Atlas.Common.Pascal.EnumTables.Shared.TEnumTableValues;
  TEnumTableRepair = Atlas.Common.Pascal.EnumTables.Shared.TEnumTableRepair;

  /// <summary>Art der Einträge und Abgleich mit den Elementen.</summary>
  TEnumTables = class
  public
    /// <summary>Art eines Elementtyps nach seinem Namen; Other, wenn der Name allein es nicht sagt.</summary>
    class function ElementOf(const ATypeName: string): TEnumTableElement; static;
    /// <summary>Bringt den Klammerwert AValue auf ANames; False, wenn nichts fehlt und nichts zu viel ist oder
    /// es nicht geht. ATree für resourcestring-Tabellen (neuer Eintrag im Abschnitt des Nachbarn).</summary>
    class function Repair(const AText: string; ATree: TSyntaxTree; AValue: TSyntaxNode; const ANames: TArray<string>;
      const AValues: TEnumTableValues; out ARepair: TEnumTableRepair): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Common.Pascal.EnumTables.Repair;

{ TEnumTables }

class function TEnumTables.ElementOf(const ATypeName: string): TEnumTableElement;
var
  mName: string;
begin
  mName := LowerCase(ATypeName);
  if MatchText(mName, ['string', 'unicodestring', 'ansistring', 'widestring', 'shortstring', 'rawbytestring',
    'utf8string']) then
  begin
    Result := TEnumTableElement.Text;
  end
  else if MatchText(mName, ['integer', 'cardinal', 'int64', 'uint64', 'byte', 'word', 'longint', 'longword',
    'shortint', 'smallint', 'nativeint', 'nativeuint', 'int8', 'int16', 'int32', 'uint8', 'uint16', 'uint32']) then
  begin
    Result := TEnumTableElement.Number;
  end
  else if MatchText(mName, ['double', 'single', 'extended', 'real', 'currency']) then
  begin
    Result := TEnumTableElement.Float;
  end
  else if MatchText(mName, ['boolean', 'bytebool', 'wordbool', 'longbool']) then
  begin
    Result := TEnumTableElement.Boolean_;
  end
  else if MatchText(mName, ['char', 'widechar', 'ansichar']) then
  begin
    Result := TEnumTableElement.Char_;
  end
  else if MatchText(mName, ['pointer', 'tclass', 'pchar', 'pansichar', 'pwidechar']) then
  begin
    Result := TEnumTableElement.Pointer_;
  end
  else if SameText(mName, 'presstringrec') then
  begin
    Result := TEnumTableElement.ResourceString_;
  end
  else
  begin
    Result := TEnumTableElement.Other;
  end;
end;

class function TEnumTables.Repair(const AText: string; ATree: TSyntaxTree; AValue: TSyntaxNode;
  const ANames: TArray<string>; const AValues: TEnumTableValues; out ARepair: TEnumTableRepair): Boolean;
begin
  Result := RepairEnumTable(AText, ATree, AValue, ANames, AValues, ARepair);
end;

end.
