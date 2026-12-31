/// <summary>Meldungsvorlagen gespeicherter Abfragen: Platzhalter finden und mit den Werten einer Zeile füllen.</summary>
unit Atlas.Common.Query.Messages;

interface

uses
  Atlas.Common.Query.Contract;

type
  /// <summary>Füllt die Platzhalter einer Meldungsvorlage.</summary>
  TQueryMessages = class abstract
  public
    /// <summary>Meldung einer gespeicherten Abfrage: {feld} durch den Wert der Spalte ersetzt, {query} durch die
    /// Abfrage, {path} durch den Pfad; unbekannte Platzhalter bleiben stehen. Den Vorgabetext für '' liefert
    /// TQueryOutput.MessageTemplate.</summary>
    class function Message(const AResult: TQueryResult; const ATemplate: string; const ARow: TQueryRow): string;
      static;
    /// <summary>Felder in geschweiften Klammern aus ATemplate ({name} → name), in Reihenfolge.</summary>
    class function Placeholders(const ATemplate: string): TArray<string>; static;
  end;

implementation

uses
  System.SysUtils;

{ TQueryMessages }

class function TQueryMessages.Message(const AResult: TQueryResult; const ATemplate: string;
  const ARow: TQueryRow): string;
var
  mName: string;
  mColumn: Integer;
begin
  Result := ATemplate;
  for mName in Placeholders(Result) do
  begin
    mColumn := AResult.ColumnOf(mName);
    if mColumn >= 0 then
    begin
      Result := StringReplace(Result, '{' + mName + '}', TQueryResult.CellText(ARow, mColumn), [rfReplaceAll]);
    end
    else if SameText(mName, 'query') then
    begin
      Result := StringReplace(Result, '{' + mName + '}', AResult.Query, [rfReplaceAll]);
    end
    else if SameText(mName, 'path') then
    begin
      Result := StringReplace(Result, '{' + mName + '}', ARow.Path, [rfReplaceAll]);
    end;
  end;
end;

class function TQueryMessages.Placeholders(const ATemplate: string): TArray<string>;
var
  mStart, mStop: Integer;
begin
  Result := nil;
  mStart := Pos('{', ATemplate);
  while mStart > 0 do
  begin
    mStop := Pos('}', ATemplate, mStart + 1);
    if mStop = 0 then
    begin
      Break;
    end;
    Result := Result + [Copy(ATemplate, mStart + 1, mStop - mStart - 1)];
    mStart := Pos('{', ATemplate, mStop + 1);
  end;
end;

end.
