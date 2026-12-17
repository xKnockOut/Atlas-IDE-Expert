/// <summary>Erzeugen-Menü: Austausch mit dem Server und Einträge aus Code-Vorlagen und Code-Aktionen, ohne VCL und
/// OTA.</summary>
/// <remarks>
/// Erzeugen-Menü (#719): Austausch mit dem Server und Einträge aus Code-
/// Vorlagen und Code-Aktionen, ohne VCL und Open Tools API.
/// Befehle des Servers (Editing.SlashMenu.Protocol) über workspace/executeCommand:
///   atlas.server.slashMenu [uri, position, endLine]: Orte und passende Schnellbefehle,
///   atlas.server.slashChoices [uri, position, endLine, name]: mögliche Argumente,
///   atlas.server.slashRun [uri, position, endLine, name, arguments]: Änderungen oder Grund.
/// endLine ist die letzte Zeile der Markierung, -1 ohne.
/// Vorlagen kommen in die Gruppe Vorlagen, wenn ihr Kontext (context: …) zu den
/// Orten passt; in Kommentaren und Strings (keine Orte) gibt es keine. Code-
/// Aktionen der Art refactor (ohne gesperrte) kommen in die Gruppe Erzeugen.
/// </remarks>
unit Atlas.Plugin.GenerateMenu.Protocol;

interface

uses
  System.Generics.Collections,
  System.SysUtils,
  System.JSON,
  Atlas.Plugin.Lsp.WorkspaceEdits,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Completion.SnippetFormat,
  Atlas.Plugin.Completion.Snippets,
  Atlas.Plugin.GenerateMenu.Entries;

type
  /// <summary>Stelle im Editor: Datei, Cursor (ab 0) und letzte Zeile der Markierung (-1 ohne).</summary>
  TAtlasGenerateSpot = record
    Uri: string;
    Line: Integer;
    Character: Integer;
    EndLine: Integer;
    /// <summary>Stelle in AUri an Zeile ALine und Zeichen ACharacter; AEndLine ist die letzte Zeile der Markierung (-1
    /// ohne).</summary>
    class function Create(const AUri: string; ALine, ACharacter, AEndLine: Integer): TAtlasGenerateSpot; static;
    /// <summary>Gibt es eine Markierung (EndLine ab 0)?</summary>
    function HasSelection: Boolean;
  end;

  /// <summary>Antwort auf atlas.server.slashMenu.</summary>
  TAtlasGenerateServerMenu = record
    /// <summary>False, wenn Schnellbefehle für die Datei aus sind (slashCommands).</summary>
    Enabled: Boolean;
    /// <summary>routine, class, record, interfaceType, interface, implementation, program; leer im Kommentar.</summary>
    Places: TArray<string>;
    Entries: TArray<TAtlasGenerateEntry>;
  end;

  TAtlasGenerateProtocol = class
  public const
    cMenuCommand = 'atlas.server.slashMenu';
    cChoicesCommand = 'atlas.server.slashChoices';
    cRunCommand = 'atlas.server.slashRun';
  public
    /// <summary>Argumente als JSON-Array-Text.</summary>
    class function MenuArguments(const ASpot: TAtlasGenerateSpot): string; static;
    /// <summary>Argumente für atlas.server.slashChoices: Stelle und Name AName des Schnellbefehls, als
    /// JSON-Array-Text.</summary>
    class function ChoicesArguments(const ASpot: TAtlasGenerateSpot; const AName: string): string; static;
    /// <summary>Argumente für atlas.server.slashRun: Stelle, Name AName und Argument AArgument, als
    /// JSON-Array-Text.</summary>
    class function RunArguments(const ASpot: TAtlasGenerateSpot; const AName, AArgument: string): string; static;
    /// <summary>Einträge der Gruppen Erzeugen und Umschließen mit der Kurzbeschreibung des Servers als
    /// Beschriftung (das Plugin setzt eigene Texte darüber). Unbekannte Felder werden übergangen.</summary>
    class function ParseMenu(const AValue: TJSONValue): TAtlasGenerateServerMenu; static;
    /// <summary>Mögliche Argumente aus der Antwort auf atlas.server.slashChoices; leer bei anderem Format.</summary>
    class function ParseChoices(const AValue: TJSONValue): TArray<string>; static;
    /// <summary>True mit AEdits, sonst False mit AReason.</summary>
    class function ParseRun(const AValue: TJSONValue; out AEdits: TArray<TLspTextEdit>;
      out AReason: string): Boolean; static;
    /// <summary>Vorlagen ohne Postfix- und Dateivorlagen (#759), deren Kontext zu APlaces passt; Source = Index
    /// in ASnippets.</summary>
    class function FromSnippets(const ASnippets: TAtlasSnippetList; const APlaces: TArray<string>):
      TArray<TAtlasGenerateEntry>; static;
    /// <summary>Code-Aktionen der Art refactor, nicht gesperrt; Source = Index in AActions.</summary>
    class function FromActions(const AActions: TArray<TLspCodeAction>): TArray<TAtlasGenerateEntry>; static;
  end;

implementation


uses
  Atlas.Plugin.Localization.Language,
  Atlas.Text.Json;

{$SCOPEDENUMS ON}

type
  /// <summary>Benutzertexte dieser Unit (#1458).</summary>
  TProtocolText = (NoAnswerFromTheServer, TheCommandChangedNothing);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TAtlasLanguage, TProtocolText] of string = (
    ('Keine Antwort des Servers',
     'Der Befehl hat nichts geändert'),
    ('No answer from the server',
     'The command changed nothing'));

/// <summary>Text AId in der Sprache der Oberfläche.</summary>
function UiText(AId: TProtocolText): string;
begin
  Result := cTexts[TAtlasTextLanguage.Current, AId];
end;
{ TAtlasGenerateSpot }

class function TAtlasGenerateSpot.Create(const AUri: string; ALine, ACharacter,
  AEndLine: Integer): TAtlasGenerateSpot;
begin
  Result.Uri := AUri;
  Result.Line := ALine;
  Result.Character := ACharacter;
  Result.EndLine := AEndLine;
end;

function TAtlasGenerateSpot.HasSelection: Boolean;
begin
  Result := EndLine >= 0;
end;

{ TAtlasGenerateProtocol }

function SpotArray(const ASpot: TAtlasGenerateSpot): TJSONArray;
var
  mPosition: TJSONObject;
begin
  mPosition := TJSONObject.Create;
  mPosition.AddPair('line', TJSONNumber.Create(ASpot.Line));
  mPosition.AddPair('character', TJSONNumber.Create(ASpot.Character));
  Result := TJSONArray.Create;
  Result.Add(ASpot.Uri);
  Result.AddElement(mPosition);
  Result.Add(ASpot.EndLine);
end;

function ArrayText(AArray: TJSONArray): string;
begin
  try
    Result := AArray.ToJSON;
  finally
    AArray.Free;
  end;
end;

{ TAtlasGenerateProtocol }

class function TAtlasGenerateProtocol.MenuArguments(const ASpot: TAtlasGenerateSpot): string;
begin
  Result := ArrayText(SpotArray(ASpot));
end;

class function TAtlasGenerateProtocol.ChoicesArguments(const ASpot: TAtlasGenerateSpot; const AName: string): string;
var
  mValues: TJSONArray;
begin
  mValues := SpotArray(ASpot);
  mValues.Add(AName);
  Result := ArrayText(mValues);
end;

class function TAtlasGenerateProtocol.RunArguments(const ASpot: TAtlasGenerateSpot; const AName,
  AArgument: string): string;
var
  mValues: TJSONArray;
begin
  mValues := SpotArray(ASpot);
  mValues.Add(AName);
  mValues.Add(AArgument);
  Result := ArrayText(mValues);
end;

/// <summary>Gruppe eines Serverbefehls; „Zuletzt“, „Vorlagen“ und Unbekanntes landen unter „Erzeugen“.</summary>
function ServerGroupOf(const AText: string): TAtlasGenerateGroup;
begin
  if not TAtlasGenerateOptions.TryParseGroup(AText, Result) or (Result = TAtlasGenerateGroup.Recent) or
    (Result = TAtlasGenerateGroup.Templates) then
  begin
    Result := TAtlasGenerateGroup.Generate;
  end;
end;

function ArgumentOf(const AText: string): TAtlasGenerateArgument;
begin
  if SameText(AText, 'required') then
  begin
    Result := TAtlasGenerateArgument.Required;
  end
  else if SameText(AText, 'optional') then
  begin
    Result := TAtlasGenerateArgument.Optional;
  end
  else
  begin
    Result := TAtlasGenerateArgument.None;
  end;
end;

/// <summary>Eintrag aus einem Element von „commands“; False ohne Objekt oder Namen.</summary>
function TryMenuEntry(const AValue: TJSONValue; out AEntry: TAtlasGenerateEntry): Boolean;
var
  mItem: TJSONObject;
begin
  Result := (AValue is TJSONObject) and (TJsonRead.Text(TJSONObject(AValue), 'name') <> '');
  if not Result then
  begin
    Exit;
  end;
  mItem := TJSONObject(AValue);
  AEntry := TAtlasGenerateEntry.Create(TAtlasGenerateKind.Slash, ServerGroupOf(TJsonRead.Text(mItem, 'group')),
    TJsonRead.Text(mItem, 'name'), TJsonRead.Text(mItem, 'summary'));
  AEntry.Detail := TJsonRead.Text(mItem, 'summary');
  AEntry.Example := TJsonRead.Text(mItem, 'example');
  AEntry.Argument := ArgumentOf(TJsonRead.Text(mItem, 'argument'));
  AEntry.HasChoices := TJsonRead.Flag(mItem, 'choices');
  AEntry.Multi := TJsonRead.Flag(mItem, 'multi');
  AEntry.Separator := TJsonRead.Text(mItem, 'separator');
  if AEntry.Separator = '' then
  begin
    AEntry.Separator := ' ';
  end;
end;
class function TAtlasGenerateProtocol.ParseMenu(const AValue: TJSONValue): TAtlasGenerateServerMenu;
var
  mRoot: TJSONObject;
  mValue: TJSONValue;
  mEntry: TAtlasGenerateEntry;
begin
  Result := Default(TAtlasGenerateServerMenu);
  Result.Places := nil;
  Result.Entries := nil;
  if not (AValue is TJSONObject) then
  begin
    Exit;
  end;
  mRoot := TJSONObject(AValue);
  Result.Enabled := TJsonRead.Flag(mRoot, 'enabled');
  Result.Places := TJsonRead.Strings(mRoot.GetValue('places'));
  if mRoot.GetValue('commands') is TJSONArray then
  begin
    for mValue in TJSONArray(mRoot.GetValue('commands')) do
    begin
      if TryMenuEntry(mValue, mEntry) then
      begin
        Result.Entries := Result.Entries + [mEntry];
      end;
    end;
  end;
end;

class function TAtlasGenerateProtocol.ParseChoices(const AValue: TJSONValue): TArray<string>;
begin
  Result := TJsonRead.Strings(AValue);
end;

class function TAtlasGenerateProtocol.ParseRun(const AValue: TJSONValue; out AEdits: TArray<TLspTextEdit>;
  out AReason: string): Boolean;
var
  mRoot: TJSONObject;
  mValue: TJSONValue;
  mEdit: TLspTextEdit;
begin
  AEdits := nil;
  AReason := '';
  Result := False;
  if not (AValue is TJSONObject) then
  begin
    AReason := UiText(TProtocolText.NoAnswerFromTheServer);
    Exit;
  end;
  mRoot := TJSONObject(AValue);
  AReason := TJsonRead.Text(mRoot, 'reason');
  if mRoot.GetValue('edits') is TJSONArray then
  begin
    for mValue in TJSONArray(mRoot.GetValue('edits')) do
    begin
      if TLspTextEdit.FromJson(mValue, mEdit) then
      begin
        AEdits := AEdits + [mEdit];
      end;
    end;
  end;
  Result := (AReason = '') and (Length(AEdits) > 0);
  if not Result and (AReason = '') then
  begin
    AReason := UiText(TProtocolText.TheCommandChangedNothing);
  end;
end;

class function TAtlasGenerateProtocol.FromSnippets(const ASnippets: TAtlasSnippetList;
  const APlaces: TArray<string>): TArray<TAtlasGenerateEntry>;
var
  mIndex: Integer;
  mEntry: TAtlasGenerateEntry;
begin
  Result := nil;
  // Kein Ort: Kommentar, String oder asm; dort passt keine Vorlage.
  if Length(APlaces) = 0 then
  begin
    Exit;
  end;
  for mIndex := 0 to High(ASnippets) do
  begin
    // Dateivorlagen (#759) gehören zu „Neu mit Atlas“, nicht an den Cursor.
    if ASnippets[mIndex].Postfix or (ASnippets[mIndex].FileKind <> '') or
      not TAtlasSnippets.FitsContext(ASnippets[mIndex].Context, APlaces) then
    begin
      Continue;
    end;
    mEntry := TAtlasGenerateEntry.Create(TAtlasGenerateKind.Snippet, TAtlasGenerateGroup.Templates,
      ASnippets[mIndex].Prefix, ASnippets[mIndex].Name);
    if mEntry.Caption = '' then
    begin
      mEntry.Caption := ASnippets[mIndex].Prefix;
    end;
    mEntry.Detail := ASnippets[mIndex].Description;
    mEntry.Source := mIndex;
    Result := Result + [mEntry];
  end;
end;

class function TAtlasGenerateProtocol.FromActions(const AActions: TArray<TLspCodeAction>):
  TArray<TAtlasGenerateEntry>;
var
  mIndex: Integer;
  mEntry: TAtlasGenerateEntry;
begin
  Result := nil;
  for mIndex := 0 to High(AActions) do
  begin
    if (AActions[mIndex].Disabled <> '') or not AActions[mIndex].Kind.StartsWith('refactor') then
    begin
      Continue;
    end;
    mEntry := TAtlasGenerateEntry.Create(TAtlasGenerateKind.Action, TAtlasGenerateGroup.Generate,
      AActions[mIndex].Title, AActions[mIndex].Title);
    mEntry.Source := mIndex;
    Result := Result + [mEntry];
  end;
end;

initialization
  TAtlasTextLanguage.AddTable('Atlas.Plugin.GenerateMenu.Protocol', cTexts[TAtlasLanguage.German], cTexts[TAtlasLanguage.English]);

end.
