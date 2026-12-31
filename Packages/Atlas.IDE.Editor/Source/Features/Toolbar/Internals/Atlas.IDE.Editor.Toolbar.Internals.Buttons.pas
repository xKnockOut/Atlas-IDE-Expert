/// <summary>Knöpfe der Editorleiste (#1101): welche da sind, was darauf steht und ob sie gehen.</summary>
/// <remarks>
/// - Belegung: Befehle, die der Palette fehlen (abgeschaltete Funktionen), fehlen auch in der Leiste; die Palette
///   selbst steht immer bereit. Abschnittsbefehle am Anfang sind angeheftet.
/// - Tooltip: Name und Taste, bei gesperrten Abschnittsknöpfen der Grund, in einer uses-Klausel das Ziel des
///   Wechsels (#1760), an „Probleme“ die Zahl der Befunde.
/// - Befehle und Tasten liest ReadCommands auf Vorrat, nie je Knopf und Takt: Das läuft über die ganze ActionList der
///   IDE.</remarks>
unit Atlas.IDE.Editor.Toolbar.Internals.Buttons;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Commands.Contract,
  Atlas.Plugin.Editor.Contract,
  Atlas.IDE.Editor.Toolbar.Contract;

type
  /// <summary>Knöpfe aus Belegung, Befehlen, Abschnitten und den Diensten des Moduls.</summary>
  TAtlasToolbarButtons = class(TInterfacedObject, IAtlasToolbarButtons)
  private
    FHooks: TAtlasToolbarHooks;
    FSections: IAtlasToolbarSections;
    FCommands: TArray<TAtlasCommand>;
    /// <summary>Tasten der Befehle, gelesen mit FCommands.</summary>
    FShortCuts: TFunc<string, string>;
    /// <summary>Text der Schaltfläche; False, wenn der Befehl fehlt.</summary>
    function CaptionOf(const AId: string; out ACaption: string): Boolean;
    /// <summary>Tooltip: ACaption und, falls belegt, die Taste.</summary>
    function KeyHint(const AId, ACaption: string): string;
    /// <summary>Abschnittsbefehl: gesperrt ohne Ziel (mit Grund im Tooltip), hervorgehoben im eigenen Abschnitt.
    /// </summary>
    procedure MarkSection(var AEntry: TAtlasToolbarEntry; ATarget: TAtlasSectionTarget; ALine, ACharacter: Integer);
    /// <summary>Zustand aus den Diensten: Befundpunkt an „Probleme“, gesperrtes Zurück bzw. Vor.</summary>
    procedure MarkHooks(var AEntry: TAtlasToolbarEntry; const AFileName: string);
  public
    /// <summary>AHooks: Dienste des Moduls; ASections: Abschnitte der Datei im Editor.</summary>
    constructor Create(const AHooks: TAtlasToolbarHooks; const ASections: IAtlasToolbarSections);
    /// <inheritdoc/>
    procedure ReadCommands;
    /// <inheritdoc/>
    function Entries(const AItems, AFileName: string; ALine, ACharacter: Integer): TArray<TAtlasToolbarEntry>;
    /// <inheritdoc/>
    function ReturnHint(const APoint: TAtlasReturnPoint): string;
    /// <inheritdoc/>
    function CommandInfos: TArray<TAtlasToolbarCommandInfo>;
  end;

implementation

uses
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Settings.ToolbarItems,
  Atlas.IDE.Editor.Toolbar.Internals.Plan;

{ TAtlasToolbarButtons }

constructor TAtlasToolbarButtons.Create(const AHooks: TAtlasToolbarHooks; const ASections: IAtlasToolbarSections);
begin
  inherited Create;
  FHooks := AHooks;
  FSections := ASections;
end;

procedure TAtlasToolbarButtons.ReadCommands;
begin
  FCommands := nil;
  if Assigned(FHooks.Commands) then
  begin
    FCommands := FHooks.Commands();
  end;
  FShortCuts := nil;
  if Assigned(FHooks.ShortCuts) then
  begin
    FShortCuts := FHooks.ShortCuts();
  end;
end;

function TAtlasToolbarButtons.CaptionOf(const AId: string; out ACaption: string): Boolean;
var
  mCommand: TAtlasCommand;
begin
  if SameText(AId, TAtlasToolbarItems.cCommandPalette) then
  begin
    ACaption := TAtlasStrings.Text(TAtlasTextId.CommandPaletteCommand);
    Exit(True);
  end;
  for mCommand in FCommands do
  begin
    if SameText(mCommand.Id, AId) then
    begin
      ACaption := TAtlasToolbarPlan.PlainCaption(mCommand.Caption);
      Exit(True);
    end;
  end;
  ACaption := '';
  Result := False;
end;

function TAtlasToolbarButtons.KeyHint(const AId, ACaption: string): string;
var
  mKey: string;
begin
  Result := ACaption;
  mKey := '';
  if Assigned(FShortCuts) then
  begin
    mKey := FShortCuts(AId);
  end;
  if mKey <> '' then
  begin
    Result := Result + ' (' + mKey + ')';
  end;
end;

function TAtlasToolbarButtons.Entries(const AItems, AFileName: string;
  ALine, ACharacter: Integer): TArray<TAtlasToolbarEntry>;
var
  mItems: TArray<string>;
  mEntry: TAtlasToolbarEntry;
  mTarget: TAtlasSectionTarget;
  mPinned, mIndex: Integer;
begin
  Result := nil;
  mItems := TAtlasToolbarItems.Parse(AItems);
  mPinned := TAtlasToolbarItems.PinnedCount(mItems);
  for mIndex := 0 to High(mItems) do
  begin
    mEntry := Default(TAtlasToolbarEntry);
    mEntry.Id := mItems[mIndex];
    if TAtlasToolbarItems.IsSeparator(mEntry.Id) then
    begin
      Result := Result + [mEntry];
    end
    else if CaptionOf(mEntry.Id, mEntry.Caption) then
    begin
      mEntry.Hint := KeyHint(mEntry.Id, mEntry.Caption);
      mEntry.Enabled := True;
      mEntry.Pinned := mIndex < mPinned;
      if TAtlasToolbarPlan.SectionTargetOf(mEntry.Id, mTarget) then
      begin
        MarkSection(mEntry, mTarget, ALine, ACharacter);
      end
      else
      begin
        MarkHooks(mEntry, AFileName);
      end;
      Result := Result + [mEntry];
    end;
  end;
end;

procedure TAtlasToolbarButtons.MarkSection(var AEntry: TAtlasToolbarEntry; ATarget: TAtlasSectionTarget;
  ALine, ACharacter: Integer);
const
  cParts: array[Boolean] of string = ('interface', 'implementation');
var
  mLine, mCharacter: Integer;
  mToImplementation: Boolean;
begin
  AEntry.Enabled := (FSections.FileName <> '') and FSections.Target(ATarget, ALine, ACharacter, mLine, mCharacter);
  if AEntry.Enabled then
  begin
    AEntry.Pressed := TAtlasToolbarPlan.SectionPressed(ATarget, FSections.SectionAt(ALine, ACharacter));
    // In einer uses-Klausel nennt der Tooltip das Ziel des Wechsels (#1760).
    if (ATarget = TAtlasSectionTarget.UsesClause) and FSections.UsesToward(ALine, ACharacter, mToImplementation) then
    begin
      AEntry.Hint := KeyHint(AEntry.Id, Format(TAtlasStrings.Text(TAtlasTextId.GotoUsesToward),
        [cParts[mToImplementation]]));
    end;
  end
  else if TAtlasToolbarPlan.SectionHint(ATarget) = TAtlasToolbarSectionHint.NoParts then
  begin
    AEntry.Hint := TAtlasStrings.Text(TAtlasTextId.EditorToolbarNoParts);
  end
  else
  begin
    AEntry.Hint := Format(TAtlasStrings.Text(TAtlasTextId.EditorToolbarNoSection), [AEntry.Caption]);
  end;
end;

procedure TAtlasToolbarButtons.MarkHooks(var AEntry: TAtlasToolbarEntry; const AFileName: string);
var
  mFindings: Integer;
begin
  case TAtlasToolbarPlan.HookOf(AEntry.Id) of
    TAtlasToolbarHook.Findings:
      if Assigned(FHooks.FindingsOf) and (AFileName <> '') then
      begin
        mFindings := FHooks.FindingsOf(AFileName);
        AEntry.Dot := mFindings > 0;
        if AEntry.Dot then
        begin
          AEntry.Hint := Format(TAtlasStrings.Text(TAtlasTextId.EditorToolbarFindings), [AEntry.Hint, mFindings]);
        end;
      end;
    TAtlasToolbarHook.Back:
      if Assigned(FHooks.CanGoBack) then
      begin
        AEntry.Enabled := FHooks.CanGoBack();
      end;
    TAtlasToolbarHook.Forward:
      if Assigned(FHooks.CanGoForward) then
      begin
        AEntry.Enabled := FHooks.CanGoForward();
      end;
  end;
end;

function TAtlasToolbarButtons.ReturnHint(const APoint: TAtlasReturnPoint): string;
begin
  if APoint.Context <> '' then
  begin
    Result := Format(TAtlasStrings.Text(TAtlasTextId.EditorToolbarReturnLineIn), [APoint.Line + 1, APoint.Context]);
  end
  else
  begin
    Result := Format(TAtlasStrings.Text(TAtlasTextId.EditorToolbarReturnLine), [APoint.Line + 1]);
  end;
end;

function TAtlasToolbarButtons.CommandInfos: TArray<TAtlasToolbarCommandInfo>;
var
  mCommand: TAtlasCommand;
begin
  Result := nil;
  if Assigned(FHooks.Commands) then
  begin
    for mCommand in FHooks.Commands() do
    begin
      Result := Result + [TAtlasToolbarCommandInfo.Create(mCommand.Id,
        TAtlasToolbarPlan.PlainCaption(mCommand.Caption))];
    end;
  end;
  Result := Result + [TAtlasToolbarCommandInfo.Create(TAtlasToolbarItems.cCommandPalette,
    TAtlasStrings.Text(TAtlasTextId.CommandPaletteCommand))];
end;

end.
