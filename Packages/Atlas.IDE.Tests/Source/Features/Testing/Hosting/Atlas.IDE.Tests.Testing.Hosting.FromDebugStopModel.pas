/// <summary>Dialog „Test aus Haltepunkt“ ohne VCL: Zeilen der Werte und der Testunit, Wahl und angehakte
/// Werte.</summary>
/// <remarks>
/// Dialog „Test aus Haltepunkt“ ohne VCL (#3990): Zeile eines Werts in der Liste, Zeile der Testunit, ob „Soll …
/// werfen“ wählbar ist, die Wahl aus den Feldern und die angehakten Werte. Der Dialog
/// (Atlas.IDE.Tests.Testing.Hosting.FromDebugStopDialog) liest nur seine Steuerelemente und gibt sie hierher.</remarks>
unit Atlas.IDE.Tests.Testing.Hosting.FromDebugStopModel;

interface

uses
  Atlas.IDE.Tests.Testing.Contract.FromDebugStop;

type
  TAtlasStopDialogModel = class
  public
    /// <summary>Zeile der Werteliste: „Name: Typ = Wert“; Felder markiert, nicht gelesene und offene Werte als
    /// Hinweis, sonst das Literal bzw. der gelesene Text.</summary>
    class function RowCaption(const ARow: TAtlasStopValueRow): string; static;
    /// <summary>Zeile der Testunit: vorhanden oder neu.</summary>
    class function UnitCaption(const ADescription: TAtlasStopDescription): string; static;
    /// <summary>Ob „Soll … werfen“ wählbar ist: nur mit einer Exception am Haltepunkt.</summary>
    class function CanRaise(const AChoice: TAtlasStopChoice): Boolean; static;
    /// <summary>Ob ARow angehakt werden kann: nur mit gelesenem Wert.</summary>
    class function CanChoose(const ARow: TAtlasStopValueRow): Boolean; static;
    /// <summary>AChoice mit den Feldern des Dialogs: Werfen (nur wenn wählbar), erwartetes Ergebnis (nur ohne
    /// Werfen) und Name, jeweils ohne Leerzeichen am Rand.</summary>
    class function Choice(const AChoice: TAtlasStopChoice; ARaisesChecked: Boolean;
      const AExpected, AName: string): TAtlasStopChoice; static;
    /// <summary>Kopie von ADescription mit den Haken AChecked je Zeile; Zeilen ohne Wert sind nie gewählt, Zeilen
    /// ohne Haken in AChecked behalten ihre Wahl.</summary>
    class function Chosen(const ADescription: TAtlasStopDescription;
      const AChecked: TArray<Boolean>): TAtlasStopDescription; static;
  end;

implementation

uses
  System.SysUtils,
  System.Math,
  Atlas.IDE.Tests.Testing.Hosting.Texts;

{ TAtlasStopDialogModel }

/// <summary>Wert der Zeile: nicht gelesen, offen (TODO), Literal bzw. gelesener Text.</summary>
function ValueText(const ARow: TAtlasStopValueRow): string;
begin
  if ARow.Text = '' then
  begin
    Result := TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.TestsFromDebugUnread);
  end
  else if ARow.Todo then
  begin
    Result := TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.TestsFromDebugTodo);
  end
  else if ARow.Literal <> '' then
  begin
    Result := ARow.Literal;
  end
  else
  begin
    Result := ARow.Text;
  end;
end;

class function TAtlasStopDialogModel.RowCaption(const ARow: TAtlasStopValueRow): string;
begin
  Result := ARow.Name;
  if ARow.Field then
  begin
    Result := TAtlasTestsHostingTexts.Fmt(TAtlasTestsHostingTextId.TestsFromDebugField, [ARow.Name]);
  end;
  Result := Result + ': ' + ARow.TypeName + ' = ' + ValueText(ARow);
end;

class function TAtlasStopDialogModel.UnitCaption(const ADescription: TAtlasStopDescription): string;
const
  cUnits: array[Boolean] of TAtlasTestsHostingTextId = (TAtlasTestsHostingTextId.TestsFromDebugNewUnit,
    TAtlasTestsHostingTextId.TestsFromDebugUnit);
begin
  Result := TAtlasTestsHostingTexts.Fmt(cUnits[ADescription.TestUnitExists], [ADescription.TestUnit]);
end;

class function TAtlasStopDialogModel.CanRaise(const AChoice: TAtlasStopChoice): Boolean;
begin
  Result := AChoice.ExceptionClass <> '';
end;

class function TAtlasStopDialogModel.CanChoose(const ARow: TAtlasStopValueRow): Boolean;
begin
  Result := ARow.Text <> '';
end;

class function TAtlasStopDialogModel.Choice(const AChoice: TAtlasStopChoice; ARaisesChecked: Boolean;
  const AExpected, AName: string): TAtlasStopChoice;
begin
  Result := AChoice;
  Result.Raises := ARaisesChecked and CanRaise(AChoice);
  Result.Expected := '';
  if not Result.Raises then
  begin
    Result.Expected := Trim(AExpected);
  end;
  Result.TestName := Trim(AName);
end;

class function TAtlasStopDialogModel.Chosen(const ADescription: TAtlasStopDescription;
  const AChecked: TArray<Boolean>): TAtlasStopDescription;
var
  mIndex: Integer;
begin
  Result := ADescription;
  // Eigene Kopie: Sonst schreibt Chosen auch in ADescription.Rows (Arrays ohne Copy-on-Write).
  Result.Rows := Copy(Result.Rows);
  for mIndex := 0 to Min(High(Result.Rows), High(AChecked)) do
  begin
    Result.Rows[mIndex].Chosen := AChecked[mIndex] and CanChoose(Result.Rows[mIndex]);
  end;
end;

end.
