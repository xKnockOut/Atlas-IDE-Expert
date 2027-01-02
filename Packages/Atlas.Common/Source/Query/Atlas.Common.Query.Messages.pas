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

/// <summary>Wert des Platzhalters AName (Spalte, query oder path) in AValue; False, wenn es ihn nicht gibt.</summary>
function ValueOf(const AResult: TQueryResult; const ARow: TQueryRow; const AName: string; out AValue: string): Boolean;
var
  mColumn: Integer;
begin
  Result := True;
  AValue := '';
  mColumn := AResult.ColumnOf(AName);
  if mColumn >= 0 then
  begin
    AValue := TQueryResult.CellText(ARow, mColumn);
  end
  else if SameText(AName, 'query') then
  begin
    AValue := AResult.Query;
  end
  else if SameText(AName, 'path') then
  begin
    AValue := ARow.Path;
  end
  else
  begin
    Result := False;
  end;
end;

class function TQueryMessages.Message(const AResult: TQueryResult; const ATemplate: string;
  const ARow: TQueryRow): string;
var
  mBuilder: TStringBuilder;
  mFrom, mStart, mStop: Integer;
  mValue: string;
begin
  // Einmal von links nach rechts: Ein eingesetzter Wert, der selbst „{path}“ enthält, bleibt, wie er ist.
  mBuilder := TStringBuilder.Create;
  try
    mFrom := 1;
    mStart := Pos('{', ATemplate);
    while mStart > 0 do
    begin
      mBuilder.Append(Copy(ATemplate, mFrom, mStart - mFrom));
      mFrom := mStart;
      mStop := Pos('}', ATemplate, mStart);
      if (mStop > 0) and ValueOf(AResult, ARow, Copy(ATemplate, mStart + 1, mStop - mStart - 1), mValue) then
      begin
        mBuilder.Append(mValue);
        mFrom := mStop + 1;
        mStart := mStop;
      end;
      mStart := Pos('{', ATemplate, mStart + 1);
    end;
    mBuilder.Append(Copy(ATemplate, mFrom, MaxInt));
    Result := mBuilder.ToString;
  finally
    mBuilder.Free;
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
