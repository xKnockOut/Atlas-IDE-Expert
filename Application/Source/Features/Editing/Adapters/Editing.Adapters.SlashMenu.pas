/// <summary>Erzeugen-Menü für workspace/executeCommand: Befehle atlas.server.slashMenu, slashChoices und slashRun
/// (#719).</summary>
/// <remarks>
/// Die Logik liegt in Editing.Internals.SlashMenu; Position und Markierung kommen vom Plugin, der Text aus dem Dokumentspeicher.
///   atlas.server.slashMenu [uri, position, endLine]: Orte an der Stelle und die
///     dort passenden Schnellbefehle, je mit Kurzbeschreibung, Beispiel,
///     Gruppe (generate/surround), Art des Arguments und ob es eine Auswahl
///     gibt. endLine ist die letzte Zeile der Markierung, -1 ohne.
///     Ergebnis: {"enabled", "places": [...], "commands": [...]}; "enabled" ist
///     false, wenn "slashCommands" für die Datei aus ist.
///   atlas.server.slashChoices [uri, position, endLine, name]: mögliche Argumente
///     (Felder für /ctor, Methoden für /override …) als Liste von Strings.
///   atlas.server.slashRun [uri, position, endLine, name, arguments]: führt den
///     Befehl aus, ohne dass im Editor etwas getippt wird. Ergebnis:
///     {"edits": [{range, newText}], "reason"}; reason ist leer, wenn es geklappt hat.
/// Dazu kommt der Menübefehl "implement" ohne Schnellbefehl: „Interface
/// implementieren“ wie in der Vervollständigung (#466) an einer gedachten leeren
/// Zeile der Klasse. Er erscheint nach /override, wenn der Klasse Methoden ihrer
/// Interfaces fehlen; die Auswahl sind diese Methoden als "IFoo.Bar", leer = alle.</remarks>
unit Editing.Adapters.SlashMenu;

interface

uses
  Atlas.Common.Pascal.Contract,
  System.SysUtils,
  System.JSON,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.JsonRpc.Contract.Commands,
  Editing.Internals.SlashCommands,
  Editing.Contract,
  Editing.Internals.SlashMenu,
  Atlas.Common.Completion.Contract;

type
  /// <summary>Delphi-Version (BDS-Nummer) je Dokument; '' = unbekannt.</summary>
  TSlashMenuVersionFunc = reference to function(const AUri: string): string;
  /// <summary>Formatstil je Dokument (#43: .editorconfig und "format").</summary>
  TSlashMenuStyleFunc = reference to function(const AUri: string): TFormatStyle;
  /// <summary>Fehlende Interface-Methoden der Klasse an APosition in AText als Einträge der Vervollständigung,
  /// alle auf einmal (#466); False ohne. Die Vervollständigung liefert sie, die Komposition reicht sie durch.
  /// </summary>
  TSlashInterfaceItemsFunc = reference to function(const AUri, AText: string; const APosition: TTextPosition;
    out AItems: TArray<TCompletionItem>): Boolean;

  /// <summary>Befehle des Erzeugen-Menüs; gehört dem Erzeuger.</summary>
  TSlashMenuProtocol = class(TNoRefCountObject, IServerCommandFeature)
  public const
    cMenuCommand = 'atlas.server.slashMenu';
    cChoicesCommand = 'atlas.server.slashChoices';
    cRunCommand = 'atlas.server.slashRun';
    /// <summary>Menübefehl „Interface implementieren“ (#466) ohne Schnellbefehl.</summary>
    cImplementName = 'implement';
  private
    FStore: IDocumentStore;
    FSourceOf: TPascalSourceFunc;
    FSlashCommandsFor: TSlashCommandsProvider;
    FDelphiVersionFor: TSlashMenuVersionFunc;
    FFormatStyleFor: TSlashMenuStyleFunc;
    FIndex: ISymbolIndex;
    FSlashHost: ISlashHost;
    FInterfaceItemsFor: TSlashInterfaceItemsFunc;
    /// <summary>True, wenn die Schnellbefehle für AUri eingeschaltet sind; abgeschaltete Befehle in ADisabled. Ohne
    /// Abfrage alle an.</summary>
    function Enabled(const AUri: string; out ADisabled: TArray<string>): Boolean;
    /// <summary>Fehlende Interface-Methoden der Klasse an ASpot als Einträge der Vervollständigung (Batch, #466);
    /// ihre Änderungen beziehen sich auf den Text mit der gedachten leeren Zeile ACommandLine.</summary>
    function MissingInterfaceMethods(const AUri, AText: string; const ASpot: TSlashSpot;
      out AItems: TArray<TCompletionItem>; out ACommandLine: Integer): Boolean;
    /// <summary>Menübefehl implement: legt die gewählten fehlenden Interface-Methoden an (AArguments leer = alle);
    /// False mit Grund in AReason.</summary>
    function RunImplement(const AUri, AText: string; const ASpot: TSlashSpot; const AArguments: string;
      out AEdits: TArray<TTextEdit>; out AReason: string): Boolean;
  public
    /// <summary>Protokoll über den Dokumentspeicher AStore und die Quelle ASourceOf der Symbole je Datei (nil =
    /// Vordefinitionen).</summary>
    constructor Create(const AStore: IDocumentStore; const ASourceOf: TPascalSourceFunc);
    /// <inheritdoc/>
    procedure RegisterCommands(const ARegistrar: IServerCommandRegistrar);
    /// <summary>Befehl atlas.server.slashMenu: Orte an der Stelle und die dort passenden Schnellbefehle als
    /// JSON.</summary>
    function ExecuteMenu(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Befehl atlas.server.slashChoices: mögliche Argumente des Befehls als Liste von Strings.</summary>
    function ExecuteChoices(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Befehl atlas.server.slashRun: führt den Befehl aus und liefert Edits und Grund ('' bei
    /// Erfolg).</summary>
    function ExecuteRun(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Ohne Zuweisung sind alle Schnellbefehle eingeschaltet.</summary>
    property SlashCommandsFor: TSlashCommandsProvider read FSlashCommandsFor write FSlashCommandsFor;
    /// <summary>Liefert die Delphi-Version zur Datei für Befehle, die von ihr abhängen.</summary>
    property DelphiVersionFor: TSlashMenuVersionFunc read FDelphiVersionFor write FDelphiVersionFor;
    /// <summary>Einrückung der Befehle (#43); ohne Zuweisung zwei Leerzeichen je Ebene.</summary>
    property FormatStyleFor: TSlashMenuStyleFunc read FFormatStyleFor write FFormatStyleFor;
    /// <summary>Index für Vorfahren aus anderen Units (/override, /ctor owner); nil ohne.</summary>
    property Index: ISymbolIndex read FIndex write FIndex;
    /// <summary>Projekt und Editor für Befehle wie /define; nil ohne.</summary>
    property SlashHost: ISlashHost read FSlashHost write FSlashHost;
    /// <summary>Für „Interface implementieren“: fehlende Methoden wie in der Vervollständigung (Namespaces, Dateien
    /// lesen, Abschnitt nach completion.interfaceSection); ohne Zuweisung fehlt der Befehl.</summary>
    property InterfaceItemsFor: TSlashInterfaceItemsFunc read FInterfaceItemsFor write FInterfaceItemsFor;
  end;

implementation

uses
  System.Generics.Collections,
  Atlas.Text.Lines,
  Atlas.Common.Documents.ConflictGuard,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.JsonRpc.Positions,
  Atlas.Common.Pascal.InterfaceStubs,
  Atlas.Common.Localization.Texts,
  Atlas.Text.Json,
  Editing.Internals.SlashContext;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TSlashMenuProtocolText = (URIPositionAndLastLine, DocumentIsNotOpen, NoMethodsOfAnInterface, NoneOfTheChosenMethods,
    CreateMissingMethodsOfThe, SlashCommandsAreSwitchedOff);

const
  cTexts: array[TSlashMenuProtocolText] of TAtlasText = (
    (De: 'Erwartet werden URI, Position und letzte Zeile der Markierung';
     En: 'URI, position and last line of the selection expected'),
    (De: 'Dokument ist nicht geöffnet'; En: 'Document is not open'),
    (De: 'Hier fehlen keine Methoden eines Interfaces'; En: 'No methods of an interface are missing here'),
    (De: 'Keine der gewählten Methoden fehlt: '; En: 'None of the chosen methods is missing: '),
    (De: 'Fehlende Methoden der Interfaces anlegen'; En: 'Create missing methods of the interfaces'),
    (De: 'Schnellbefehle sind für diese Datei abgeschaltet (slashCommands)';
     En: 'Slash commands are switched off for this file (slashCommands)'));

{$SCOPEDENUMS OFF}

/// <summary>Dokument zur URI und Stelle samt Markierung aus den ersten drei Argumenten.</summary>
function ReadSpot(const AStore: IDocumentStore; const AArguments: TJSONArray; ACount: Integer; out AUri: string;
  out ASpot: TSlashSpot): ITextDocument;
var
  mPosition: TTextPosition;
  mEndLine: Integer;
begin
  if (AArguments = nil) or (AArguments.Count < ACount) or not (AArguments.Items[0] is TJSONString) then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams, cTexts[TSlashMenuProtocolText.URIPositionAndLastLine].Text);
  end;
  AUri := AArguments.Items[0].Value;
  if not AStore.TryGet(AUri, Result) then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams, cTexts[TSlashMenuProtocolText.DocumentIsNotOpen].Text);
  end;
  mPosition := TLspPositions.ReadPosition(AArguments.Items[1]);
  mEndLine := -1;
  if AArguments.Items[2] is TJSONNumber then
  begin
    mEndLine := TJSONNumber(AArguments.Items[2]).AsInt;
  end;
  ASpot := TSlashSpot.Create(mPosition.Line, mPosition.Character, mEndLine);
end;

function StringAt(const AArguments: TJSONArray; AIndex: Integer): string;
begin
  Result := '';
  if (AArguments.Count > AIndex) and (AArguments.Items[AIndex] is TJSONString) then
  begin
    Result := AArguments.Items[AIndex].Value;
  end;
end;

function Contains(const AList: TArray<string>; const AName: string): Boolean;
var
  mItem: string;
begin
  Result := False;
  for mItem in AList do
  begin
    if SameText(Trim(mItem), Trim(AName)) then
    begin
      Exit(True);
    end;
  end;
end;

{ TSlashMenuProtocol }

constructor TSlashMenuProtocol.Create(const AStore: IDocumentStore; const ASourceOf: TPascalSourceFunc);
begin
  inherited Create;
  FStore := AStore;
  FSourceOf := ASourceOf;
end;

procedure TSlashMenuProtocol.RegisterCommands(const ARegistrar: IServerCommandRegistrar);
begin
  ARegistrar.Register(cMenuCommand, ExecuteMenu);
  ARegistrar.Register(cChoicesCommand, ExecuteChoices);
  ARegistrar.Register(cRunCommand, ExecuteRun);
end;

function TSlashMenuProtocol.Enabled(const AUri: string; out ADisabled: TArray<string>): Boolean;
begin
  ADisabled := nil;
  Result := True;
  if Assigned(FSlashCommandsFor) then
  begin
    Result := FSlashCommandsFor(AUri, ADisabled);
  end;
end;

function TSlashMenuProtocol.MissingInterfaceMethods(const AUri, AText: string; const ASpot: TSlashSpot;
  out AItems: TArray<TCompletionItem>; out ACommandLine: Integer): Boolean;
var
  mVirtual, mLine: string;
  mWrapUntil: Integer;
begin
  AItems := nil;
  ACommandLine := -1;
  Result := False;
  if not Assigned(FInterfaceItemsFor) or ASpot.HasSelection then
  begin
    Exit;
  end;
  // Gedachte leere Zeile wie für einen Schnellbefehl; dort bietet die Vervollständigung alle fehlenden Methoden an.
  if not TSlashMenu.Prepare(AText, TSlashSpot.Create(ASpot.Line, ASpot.Character, -1), '', mVirtual, ACommandLine,
    mWrapUntil) then
  begin
    Exit;
  end;
  mLine := TTextLines.SplitLines(mVirtual)[ACommandLine];
  Result := FInterfaceItemsFor(AUri, mVirtual, TTextPosition.Create(ACommandLine, Length(mLine)), AItems);
  if not Result then
  begin
    AItems := nil;
  end;
end;

function TSlashMenuProtocol.RunImplement(const AUri, AText: string; const ASpot: TSlashSpot; const AArguments: string;
  out AEdits: TArray<TTextEdit>; out AReason: string): Boolean;
var
  mItems: TArray<TCompletionItem>;
  mItem: TCompletionItem;
  mCommandLine: Integer;
  mChosen: TArray<string>;
  mEdits: TArray<TTextEdit>;
  mLineBreak: string;
begin
  AEdits := nil;
  AReason := '';
  if not MissingInterfaceMethods(AUri, AText, ASpot, mItems, mCommandLine) then
  begin
    AReason := cTexts[TSlashMenuProtocolText.NoMethodsOfAnInterface].Text;
    Exit(False);
  end;
  mChosen := AArguments.Split([',', ';'], TStringSplitOptions.ExcludeEmpty);
  mEdits := nil;
  for mItem in mItems do
  begin
    if (Length(mChosen) = 0) or Contains(mChosen, mItem.Container + '.' + mItem.Name) or
      Contains(mChosen, mItem.Name) then
    begin
      mEdits := mEdits + mItem.AdditionalEdits;
    end;
  end;
  if Length(mEdits) = 0 then
  begin
    AReason := cTexts[TSlashMenuProtocolText.NoneOfTheChosenMethods].Text + AArguments;
    Exit(False);
  end;
  mLineBreak := TTextLines.LineBreakOf(AText);
  AEdits := TSlashMenu.MapEdits(TInterfaceStubs.Merge(mEdits), mCommandLine, '', mLineBreak);
  Result := not TConflictGuard.Touches(AText, AEdits, AReason);
  if not Result then
  begin
    AEdits := nil;
  end;
end;

function TSlashMenuProtocol.ExecuteMenu(const AArguments: TJSONArray): TJSONValue;
var
  mUri: string;
  mSpot: TSlashSpot;
  mDocument: ITextDocument;
  mDisabled: TArray<string>;
  mIsEnabled: Boolean;
  mPlaces: TSlashPlaces;
  mEntry: TSlashMenuEntry;
  mCommand: TSlashCommand;
  mCommands: TJSONArray;
  mItem: TJSONObject;
  mMissing: TArray<TCompletionItem>;
  mCommandLine: Integer;

  procedure AddImplement;
  begin
    mItem := TJSONObject.Create;
    mItem.AddPair('name', cImplementName);
    mItem.AddPair('summary', cTexts[TSlashMenuProtocolText.CreateMissingMethodsOfThe].Text);
    mItem.AddPair('example', '');
    mItem.AddPair('group', TSlashMenu.GroupName(TSlashGroup.Generate));
    mItem.AddPair('argument', TSlashMenu.ArgumentName(TSlashArgument.Optional));
    mItem.AddPair('choices', TJSONBool.Create(True));
    mItem.AddPair('multi', TJSONBool.Create(True));
    mItem.AddPair('separator', ', ');
    mCommands.AddElement(mItem);
  end;

begin
  mDocument := ReadSpot(FStore, AArguments, 3, mUri, mSpot);
  mIsEnabled := Enabled(mUri, mDisabled);
  mPlaces := TSlashMenu.PlacesAt(mDocument.Text, mSpot);
  Result := TJSONObject.Create;
  try
    TJSONObject(Result).AddPair('enabled', TJSONBool.Create(mIsEnabled));
    TJSONObject(Result).AddPair('places', TJsonBuild.Strings(TSlashMenu.PlaceNames(mPlaces)));
    mCommands := TJSONArray.Create;
    TJSONObject(Result).AddPair('commands', mCommands);
    if not mIsEnabled then
    begin
      Exit;
    end;
    for mEntry in TSlashMenu.Catalog do
    begin
      if Contains(mDisabled, mEntry.Name) or not TSlashMenu.Fits(mEntry, mPlaces, mSpot.HasSelection) or
        not TSlashCommandRegistry.Shared.Find(mEntry.Name, mCommand) then
      begin
        Continue;
      end;
      mItem := TJSONObject.Create;
      mItem.AddPair('name', mEntry.Name);
      mItem.AddPair('summary', mCommand.Summary);
      mItem.AddPair('example', mCommand.Example);
      mItem.AddPair('group', TSlashMenu.GroupName(mEntry.Group));
      mItem.AddPair('argument', TSlashMenu.ArgumentName(mEntry.Argument));
      mItem.AddPair('choices', TJSONBool.Create(mEntry.HasChoices));
      mItem.AddPair('multi', TJSONBool.Create(mEntry.Multi));
      mItem.AddPair('separator', mEntry.Separator);
      mCommands.AddElement(mItem);
      // „Interface implementieren“ (#466) direkt nach /override, weil beide fehlende Methoden anlegen.
      if SameText(mEntry.Name, 'override') and MissingInterfaceMethods(mUri, mDocument.Text, mSpot, mMissing,
        mCommandLine) then
      begin
        AddImplement;
      end;
    end;
  except
    Result.Free;
    raise;
  end;
end;

function TSlashMenuProtocol.ExecuteChoices(const AArguments: TJSONArray): TJSONValue;
var
  mUri: string;
  mSpot: TSlashSpot;
  mDocument: ITextDocument;
  mMissing: TArray<TCompletionItem>;
  mItem: TCompletionItem;
  mCommandLine: Integer;
  mNames: TArray<string>;
begin
  mDocument := ReadSpot(FStore, AArguments, 4, mUri, mSpot);
  if SameText(StringAt(AArguments, 3), cImplementName) then
  begin
    mNames := nil;
    if MissingInterfaceMethods(mUri, mDocument.Text, mSpot, mMissing, mCommandLine) then
    begin
      for mItem in mMissing do
      begin
        mNames := mNames + [mItem.Container + '.' + mItem.Name];
      end;
    end;
    Exit(TJsonBuild.Strings(mNames));
  end;
  Result := TJsonBuild.Strings(TSlashMenu.Choices(mDocument.Text, mSpot, StringAt(AArguments, 3), FIndex));
end;

function TSlashMenuProtocol.ExecuteRun(const AArguments: TJSONArray): TJSONValue;
var
  mUri, mVersion, mReason: string;
  mStyle: TFormatStyle;
  mSpot: TSlashSpot;
  mDocument: ITextDocument;
  mDisabled: TArray<string>;
  mEdits: TArray<TTextEdit>;
begin
  mDocument := ReadSpot(FStore, AArguments, 4, mUri, mSpot);
  mEdits := nil;
  if not Enabled(mUri, mDisabled) then
  begin
    mReason := cTexts[TSlashMenuProtocolText.SlashCommandsAreSwitchedOff].Text;
  end
  else
  begin
    mVersion := '';
    if Assigned(FDelphiVersionFor) then
    begin
      mVersion := FDelphiVersionFor(mUri);
    end;
    mStyle := TFormatStyle.Default;
    if Assigned(FFormatStyleFor) then
    begin
      mStyle := FFormatStyleFor(mUri);
    end;
    if SameText(StringAt(AArguments, 3), cImplementName) then
    begin
      RunImplement(mUri, mDocument.Text, mSpot, StringAt(AArguments, 4), mEdits, mReason);
    end
    else
    begin
      TSlashMenu.Run(TSlashCommandRegistry.Shared, mDocument.Text, mSpot,
        TSlashMenuCall.Create(StringAt(AArguments, 3), StringAt(AArguments, 4),
        TSlashEnvironment.Create(nil, mDisabled, FIndex, mVersion, mUri, FSlashHost).WithStyle(mStyle)
          .WithSource(FSourceOf)), mEdits,
          mReason);
    end;
  end;
  Result := TJSONObject.Create;
  try
    TJSONObject(Result).AddPair('edits', TLspPositions.EditsToJson(mEdits));
    TJSONObject(Result).AddPair('reason', mReason);
  except
    Result.Free;
    raise;
  end;
end;

initialization
  TAtlasTextTables.Add('Editing.Adapters.SlashMenu', cTexts);

end.
