/// <summary>Einrückung beim Tippen ohne VCL und Open Tools API: Argumente, Antwort und ob sie noch passt.</summary>
/// <remarks>
/// Einrückung beim Tippen (#1827), Plugin-Kern ohne VCL und Open Tools API:
/// Argumente für atlas.server.smartIndent bauen, die Antwort lesen und
/// entscheiden, ob sie noch passt.
/// - Nach Enter fragt die IDE-Schicht im Hintergrund; kommt die Antwort, gilt sie
///   nur, wenn Datei, Zeile und Text der neuen Zeile und der Zeile darüber
///   unverändert sind und die Schreibmarke noch in dieser Zeile vor dem Text
///   steht (schnelles Tippen verwirft sie).
/// - Eine Zeile "/befehl" über der neuen Zeile gehört den Schnellbefehlen (#293);
///   dann fragt Atlas nicht.
/// - Einfügen (#1832): nur die Spalte einer Anweisung am Anfang einer Zeile.
/// - begin getippt (#3322): Steht in der Zeile nur begin und die Schreibmarke
///   dahinter, fragt Atlas, ob es auf die Spalte von if/else/for/while/with
///   gehört; die Antwort gilt, solange Zeile und Schreibmarke so bleiben.
/// - Shift+Enter (#3327) fragt nicht; das entscheidet Atlas.IDE.Editor.Typing.Hosting.EnterWatch.</remarks>
unit Atlas.IDE.Editor.Typing.Internals.SmartIndent;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.Plugin.Lsp.WorkspaceEdits,
  Atlas.IDE.Editor.Typing.Contract.SmartIndent;

type
  TAtlasSmartIndent = class
  public const
    /// <summary>Viertes Argument: nur die Spalte (Einfügen) bzw. begin getippt.</summary>
    cColumnMode = 'column';
    cBeginMode = cAtlasSmartIndentBeginMode;
  public
    /// <summary>Soll Atlas nach Enter fragen? Nicht unter einer Zeile "/befehl" (Schnellbefehl, #293).</summary>
    class function Applies(const APreviousText: string): Boolean; static;
    /// <summary>Pascal-Quelltext (.pas, .dpr, .dpk, .inc)? Nur dort fragt Atlas.</summary>
    class function IsSource(const AFileName: string): Boolean; static;
    /// <summary>Argumente als JSON-Text: URI, Zeile, Editor-Optionen; AColumnOnly für das Einfügen.</summary>
    class function Arguments(const AUri: string; ALine, ATabSize: Integer; AInsertSpaces, AColumnOnly: Boolean):
      string; overload; static;
    /// <summary>Wie oben mit Modus AMode als viertem Argument ('' ohne).</summary>
    class function Arguments(const AUri: string; ALine, ATabSize: Integer; AInsertSpaces: Boolean;
      const AMode: string): string; overload; static;
    /// <summary>Die Zeile enthält nur begin, und die Schreibmarke (ACursorIndex, 0-basiert) steht direkt dahinter.
    /// </summary>
    class function TypedBegin(const ALineText: string; ACursorIndex: Integer): Boolean; static;
    /// <summary>Gilt die Antwort auf "begin getippt" für AAsked noch? Wie StillValid, die Schreibmarke aber hinter
    /// begin.</summary>
    class function StillTyped(const AAsked, ANow: TAtlasSmartIndentAsked; ACursorLine, ACursorIndex: Integer):
      Boolean; static;
    /// <summary>Antwort nach Enter, Änderungen nach ihrem Anfang aufsteigend; False bei null oder ungültiger
    /// Antwort.</summary>
    class function ReadAnswer(const AValue: TJSONValue; out AAnswer: TAtlasSmartIndentAnswer): Boolean; static;
    /// <summary>Antwort im Spaltenmodus; False bei null.</summary>
    class function ReadColumn(const AValue: TJSONValue; out AColumn: Integer): Boolean; static;
    /// <summary>Gilt die Antwort für AAsked noch? ANow: Stand jetzt; ACursorCharacter: Schreibmarke in der neuen
    /// Zeile (0-basiert), ACursorLine ihre Zeile.</summary>
    class function StillValid(const AAsked, ANow: TAtlasSmartIndentAsked; ACursorLine, ACursorCharacter: Integer):
      Boolean; static;
  end;

implementation

uses
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  Atlas.Text.PathKeys,
  Atlas.IDE.Editor.Framework.Typing.SlashTrigger,
  Atlas.Plugin.Editor.SourceFiles,
  Atlas.Plugin.Lsp.TextChanges;

{ TAtlasSmartIndent }

class function TAtlasSmartIndent.Applies(const APreviousText: string): Boolean;
begin
  Result := TAtlasSlashTrigger.Detect(APreviousText, '') <> TAtlasSlashKind.Command;
end;

class function TAtlasSmartIndent.IsSource(const AFileName: string): Boolean;
begin
  Result := TAtlasSourceFiles.IsPascal(AFileName);
end;

class function TAtlasSmartIndent.Arguments(const AUri: string; ALine, ATabSize: Integer;
  AInsertSpaces, AColumnOnly: Boolean): string;
begin
  if AColumnOnly then
  begin
    Result := Arguments(AUri, ALine, ATabSize, AInsertSpaces, cColumnMode);
  end
  else
  begin
    Result := Arguments(AUri, ALine, ATabSize, AInsertSpaces, '');
  end;
end;

class function TAtlasSmartIndent.Arguments(const AUri: string; ALine, ATabSize: Integer; AInsertSpaces: Boolean;
  const AMode: string): string;
var
  mValues: TJSONArray;
  mOptions: TJSONObject;
begin
  mValues := TJSONArray.Create;
  try
    mValues.Add(AUri);
    mValues.Add(ALine);
    mOptions := TJSONObject.Create;
    mOptions.AddPair('tabSize', TJSONNumber.Create(ATabSize));
    mOptions.AddPair('insertSpaces', TJSONBool.Create(AInsertSpaces));
    mValues.AddElement(mOptions);
    if AMode <> '' then
    begin
      mValues.Add(AMode);
    end;
    Result := mValues.ToJSON([]);
  finally
    mValues.Free;
  end;
end;

/// <summary>Position aus {line, character}.</summary>
function ReadPosition(const AValue: TJSONValue; out APosition: TLspTextPosition): Boolean;
begin
  APosition := Default(TLspTextPosition);
  Result := (AValue is TJSONObject) and AValue.TryGetValue<Integer>('line', APosition.Line) and
    AValue.TryGetValue<Integer>('character', APosition.Character);
end;

/// <summary>AEdits nach ihrem Anfang aufsteigend, bei Gleichstand in ihrer Reihenfolge.</summary>
function Sorted(const AEdits: TArray<TLspTextEdit>): TArray<TLspTextEdit>;
var
  mIndex, mOther: Integer;
  mEdit: TLspTextEdit;
begin
  Result := Copy(AEdits);
  for mIndex := 1 to High(Result) do
  begin
    mEdit := Result[mIndex];
    mOther := mIndex - 1;
    while (mOther >= 0) and (TLspTextPosition.Compare(Result[mOther].StartPos, mEdit.StartPos) > 0) do
    begin
      Result[mOther + 1] := Result[mOther];
      Dec(mOther);
    end;
    Result[mOther + 1] := mEdit;
  end;
end;

class function TAtlasSmartIndent.ReadAnswer(const AValue: TJSONValue; out AAnswer: TAtlasSmartIndentAnswer): Boolean;
var
  mEdits: TJSONArray;
  mItem: TJSONValue;
  mEdit: TLspTextEdit;
begin
  AAnswer := Default(TAtlasSmartIndentAnswer);
  Result := (AValue is TJSONObject) and ReadPosition(TJSONObject(AValue).GetValue('cursor'), AAnswer.Cursor) and
    TJSONObject(AValue).TryGetValue<TJSONArray>('edits', mEdits);
  if not Result then
  begin
    Exit;
  end;
  for mItem in mEdits do
  begin
    if not TLspTextEdit.FromJson(mItem, mEdit) then
    begin
      Exit(False);
    end;
    AAnswer.Edits := AAnswer.Edits + [mEdit];
  end;
  AAnswer.Edits := Sorted(AAnswer.Edits);
end;

class function TAtlasSmartIndent.ReadColumn(const AValue: TJSONValue; out AColumn: Integer): Boolean;
begin
  AColumn := 0;
  Result := (AValue is TJSONObject) and AValue.TryGetValue<Integer>('column', AColumn) and (AColumn >= 0);
end;

class function TAtlasSmartIndent.StillValid(const AAsked, ANow: TAtlasSmartIndentAsked;
  ACursorLine, ACursorCharacter: Integer): Boolean;
begin
  Result := TPathKeys.Same(AAsked.FileName, ANow.FileName) and (AAsked.Line = ANow.Line) and
    (AAsked.LineText = ANow.LineText) and (AAsked.PreviousText = ANow.PreviousText) and (ACursorLine = AAsked.Line);
  // Vor der Schreibmarke darf nur Leerraum stehen (sie steht noch am Anfang der Zeile).
  Result := Result and (Trim(Copy(ANow.LineText, 1, ACursorCharacter)) = '');
end;

class function TAtlasSmartIndent.TypedBegin(const ALineText: string; ACursorIndex: Integer): Boolean;
begin
  Result := SameText(Trim(ALineText), 'begin') and SameText(TrimLeft(Copy(ALineText, 1, ACursorIndex)), 'begin');
end;

class function TAtlasSmartIndent.StillTyped(const AAsked, ANow: TAtlasSmartIndentAsked;
  ACursorLine, ACursorIndex: Integer): Boolean;
begin
  Result := TPathKeys.Same(AAsked.FileName, ANow.FileName) and (AAsked.Line = ANow.Line) and
    (AAsked.LineText = ANow.LineText) and (AAsked.PreviousText = ANow.PreviousText) and
    (ACursorLine = AAsked.Line) and TypedBegin(ANow.LineText, ACursorIndex);
end;

end.
