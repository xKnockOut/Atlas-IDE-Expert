/// <summary>Einfügen als Delphi-Typen ohne Protokollbezug: erkennt den Inhalt der Zwischenablage und erzeugt Typen bzw.
/// eine Konstante.</summary>
/// <remarks>
/// Einfügen als Delphi-Typen (#2558) ohne Protokollbezug: erkennt den Inhalt der Zwischenablage (JSON-Objekt oder
/// Array von Objekten, Markdown-Tabelle, TSV, CSV) und erzeugt daraus Typen (Editing.Internals.PasteAsTypes.Json) bzw. Record-Typ
/// und Array-Konstante (Editing.Internals.PasteAsTypes.Tables). Steht die Einfügestelle in einem type-Abschnitt, entfällt das
/// Wort type. Mehr als cMaxLength Zeichen liest Atlas nicht, damit das Einfügen nicht einfriert.</remarks>
unit Editing.Internals.PasteAsTypes;

interface

uses
  Editing.Internals.PasteAsTypes.Code;

{$SCOPEDENUMS ON}

type
  TPasteAsKind = (None, Json, Table, TooLarge);

  TPasteAsTypes = record
  public const
    /// <summary>Größte Zwischenablage in Zeichen (1 MiB).</summary>
    cMaxLength = 1024 * 1024;
  public
    /// <summary>Code für AText; Art des erkannten Inhalts (None: nichts erkannt, TooLarge: zu groß, ACode leer).
    /// </summary>
    class function Convert(const AText: string; const AOptions: TPasteAsOptions; out ACode: string): TPasteAsKind;
      static;
    /// <summary>Liegt die Einfügestelle in Zeile ALine (0-basiert) von ADocument in einem type-Abschnitt? Gezählt
    /// wird die letzte Zeile mit Code davor.</summary>
    class function InTypeSection(const ADocument: string; ALine: Integer): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TreeCache,
  Editing.Internals.TypeCommands,
  Editing.Internals.PasteAsTypes.Json,
  Editing.Internals.PasteAsTypes.Tables;

/// <summary>Code für JSON in AText; False, wenn es kein JSON-Objekt bzw. Array von Objekten ist.</summary>
function ConvertJson(const AText: string; const AOptions: TPasteAsOptions; out ACode: string): Boolean;
var
  mValue: TJSONValue;
  mText: string;
begin
  ACode := '';
  mText := Trim(AText);
  if not (mText.StartsWith('{') or mText.StartsWith('[')) then
  begin
    Exit(False);
  end;
  mValue := TJSONObject.ParseJSONValue(mText);
  try
    Result := (mValue <> nil) and TPasteAsJson.Convert(mValue, AOptions, ACode);
  finally
    mValue.Free;
  end;
end;

{ TPasteAsTypes }

class function TPasteAsTypes.Convert(const AText: string; const AOptions: TPasteAsOptions;
  out ACode: string): TPasteAsKind;
var
  mTable: TPasteAsTable;
begin
  ACode := '';
  if Length(AText) > cMaxLength then
  begin
    Result := TPasteAsKind.TooLarge;
  end
  else if ConvertJson(AText, AOptions, ACode) then
  begin
    Result := TPasteAsKind.Json;
  end
  else if TPasteAsTables.Parse(AText, mTable) then
  begin
    ACode := TPasteAsTables.Convert(mTable, AOptions);
    Result := TPasteAsKind.Table;
  end
  else
  begin
    Result := TPasteAsKind.None;
  end;
end;

class function TPasteAsTypes.InTypeSection(const ADocument: string; ALine: Integer): Boolean;
var
  mLines: TArray<string>;
  mLine: Integer;
  mTree: TSyntaxTree;
begin
  mLines := ADocument.Split([#13#10, #10]);
  mLine := ALine - 1;
  while (mLine >= 0) and (mLine <= High(mLines)) and (Trim(mLines[mLine]) = '') do
  begin
    Dec(mLine);
  end;
  if (mLine < 0) or (mLine > High(mLines)) then
  begin
    Exit(False);
  end;
  mTree := TSyntaxTreeCache.Parse(ADocument);
  try
    Result := InTypeSectionAt(mTree, mLine);
  finally
    mTree.Free;
  end;
end;

end.
