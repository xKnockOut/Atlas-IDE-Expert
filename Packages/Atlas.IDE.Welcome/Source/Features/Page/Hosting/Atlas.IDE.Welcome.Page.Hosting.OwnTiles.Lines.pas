/// <summary>Zeilen und Texte eigener Kacheln ohne Steuerelement: Titelzusatz, Zustände, Fußzeile und Zahlen.</summary>
/// <remarks>
/// Was eine eigene Kachel (#3807) in welchem Zustand sagt, ohne VCL: Die Ansichten
/// (Atlas.IDE.Welcome.Page.Hosting.OwnTiles.*) zeichnen nur, was hier herauskommt. Farben stehen hier als Bedeutung
/// (TAtlasOwnTileTone), die Ansicht nimmt dafür die Farben des IDE-Themas.</remarks>
unit Atlas.IDE.Welcome.Page.Hosting.OwnTiles.Lines;

interface

uses
  Atlas.IDE.Welcome.Page.Contract.OwnTileStates,
  Atlas.IDE.Welcome.Page.Contract.Rules,
  Atlas.Plugin.OwnTiles.Contract;

type
{$SCOPEDENUMS ON}
  /// <summary>Bedeutung einer Zahl; bestimmt ihre Farbe.</summary>
  TAtlasOwnTileTone = (Plain, Failure, Warning, Success);
{$SCOPEDENUMS OFF}

  /// <summary>Meldung im Inhalt einer Kachel mit den Knöpfen darunter.</summary>
  TAtlasOwnTileMessage = record
    /// <summary>Text; '' = keine Meldung.</summary>
    Text: string;
    /// <summary>Fehler (Fehlerfarbe) statt Hinweis (gedämpft).</summary>
    Failed: Boolean;
    /// <summary>Knopf „Wiederholen“.</summary>
    Retry: Boolean;
    /// <summary>Knopf „Bearbeiten …“.</summary>
    Edit: Boolean;
  end;

  /// <summary>Eine große Zahl mit Beschriftung.</summary>
  TAtlasOwnTileNumberCell = record
    /// <summary>Zahl als Text; „–“, solange sie unbekannt ist.</summary>
    Value: string;
    /// <summary>Beschriftung darunter.</summary>
    Caption: string;
    /// <summary>Warum die Zahl fehlt; '' bei einer bekannten.</summary>
    Hint: string;
    /// <summary>Bedeutung der Zahl.</summary>
    Tone: TAtlasOwnTileTone;
  end;

  /// <summary>Texte und Zeilen einer eigenen Kachel.</summary>
  TAtlasOwnTileLines = class
  public const
    /// <summary>Trennt zwei Angaben in einer Zeile.</summary>
    cSeparator = ' · ';
    /// <summary>Steht für eine unbekannte Zahl.</summary>
    cUnknown = '–';
  public
    /// <summary>Name der Art AKind.</summary>
    class function KindText(AKind: TAtlasOwnTileKind): string; static;
    /// <summary>Titel von ATile; bei Zahlen mit dem Projekt AProject ('' = ohne), ohne eigenen Titel der Name der Art.
    /// </summary>
    class function Title(const ATile: TAtlasOwnTile; const AProject: string): string; static;
    /// <summary>Kurze Beschreibung von ATile für „Bereich hinzufügen“.</summary>
    class function Description(const ATile: TAtlasOwnTile): string; static;
    /// <summary>Zusatz rechts in der Titelzeile einer Abfrage: „12 · vor 2 Min.“, „Lädt …“, „Fehlgeschlagen“; ''
    /// ohne Treffer. Alter nach ARules.</summary>
    class function QueryNote(const AHits: TAtlasOwnTileHits; ANowUtc: TDateTime;
      const ARules: IAtlasWelcomeContinueRules): string; static;
    /// <summary>Werden die Treffer aus AHits gezeigt?</summary>
    class function ShowsItems(const AHits: TAtlasOwnTileHits): Boolean; static;
    /// <summary>Meldung der Abfrage ATile im Stand AHits; ACanEdit: „Bearbeiten …“ gibt es.</summary>
    class function QueryMessage(const ATile: TAtlasOwnTile; const AHits: TAtlasOwnTileHits;
      ACanEdit: Boolean): TAtlasOwnTileMessage; static;
    /// <summary>Zeile unter den Treffern: „+ 7 weitere · Klick öffnet die Vorschau“; '' ohne Treffer.</summary>
    class function FootText(const AHits: TAtlasOwnTileHits): string; static;
    /// <summary>Die vier Zahlen des Projekts; leer ohne Projekt.</summary>
    class function Cells(const ANumbers: TAtlasOwnTileNumbers): TArray<TAtlasOwnTileNumberCell>; static;
    /// <summary>Hinweis AText als Meldung ohne Knöpfe.</summary>
    class function Hint(const AText: string): TAtlasOwnTileMessage; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Welcome.Page.Hosting.Age,
  Atlas.IDE.Welcome.Page.Hosting.OwnTiles.Texts;

const
  cKindTexts: array[TAtlasOwnTileKind] of TAtlasOwnTileTextId = (TAtlasOwnTileTextId.KindQuery,
    TAtlasOwnTileTextId.KindNote, TAtlasOwnTileTextId.KindLinks, TAtlasOwnTileTextId.KindNumbers);
  cDescriptions: array[TAtlasOwnTileKind] of TAtlasOwnTileTextId = (TAtlasOwnTileTextId.DescriptionQuery,
    TAtlasOwnTileTextId.DescriptionNote, TAtlasOwnTileTextId.DescriptionLinks,
    TAtlasOwnTileTextId.DescriptionNumbers);

/// <summary>Bekannte Zahl AValue mit der Beschriftung ACaption und der Bedeutung ATone; eine Null ist nie rot oder
/// gelb.</summary>
function CountCell(AValue: Integer; ACaption: TAtlasOwnTileTextId; ATone: TAtlasOwnTileTone): TAtlasOwnTileNumberCell;
begin
  Result.Value := IntToStr(AValue);
  Result.Caption := TAtlasOwnTileStrings.Text(ACaption);
  Result.Hint := '';
  Result.Tone := ATone;
  if AValue = 0 then
  begin
    Result.Tone := TAtlasOwnTileTone.Plain;
  end;
end;

/// <summary>Unbekannte Zahl mit der Beschriftung ACaption und dem Grund AReason.</summary>
function UnknownCell(ACaption, AReason: TAtlasOwnTileTextId): TAtlasOwnTileNumberCell;
begin
  Result.Value := TAtlasOwnTileLines.cUnknown;
  Result.Caption := TAtlasOwnTileStrings.Text(ACaption);
  Result.Hint := TAtlasOwnTileStrings.Text(AReason);
  Result.Tone := TAtlasOwnTileTone.Plain;
end;

/// <summary>Zelle der Befunde: AValue, wenn AKnown, sonst unbekannt.</summary>
function FindingCell(AKnown: Boolean; AValue: Integer; ACaption: TAtlasOwnTileTextId;
  ATone: TAtlasOwnTileTone): TAtlasOwnTileNumberCell;
begin
  if AKnown then
  begin
    Result := CountCell(AValue, ACaption, ATone);
  end
  else
  begin
    Result := UnknownCell(ACaption, TAtlasOwnTileTextId.NotChecked);
  end;
end;

/// <summary>Zelle des letzten Testlaufs: „212/214“.</summary>
function TestsCell(const ANumbers: TAtlasOwnTileNumbers): TAtlasOwnTileNumberCell;
begin
  if not ANumbers.TestsKnown then
  begin
    Exit(UnknownCell(TAtlasOwnTileTextId.TestsPassed, TAtlasOwnTileTextId.NoTestRun));
  end;
  Result := CountCell(ANumbers.TestsPassed, TAtlasOwnTileTextId.TestsPassed, TAtlasOwnTileTone.Success);
  Result.Value := Format('%d/%d', [ANumbers.TestsPassed, ANumbers.TestsTotal]);
end;

/// <summary>Zelle der offenen TODOs.</summary>
function TodosCell(const ANumbers: TAtlasOwnTileNumbers): TAtlasOwnTileNumberCell;
begin
  if ANumbers.TodosKnown then
  begin
    Result := CountCell(ANumbers.Todos, TAtlasOwnTileTextId.OpenTodos, TAtlasOwnTileTone.Plain);
  end
  else
  begin
    Result := UnknownCell(TAtlasOwnTileTextId.OpenTodos, TAtlasOwnTileTextId.TodosNotCounted);
  end;
end;

/// <summary>„Keine Issues gefunden …“ mit der Verbindung von ATile.</summary>
function EmptyText(const ATile: TAtlasOwnTile): string;
begin
  if ATile.Connection = '' then
  begin
    Result := TAtlasOwnTileStrings.Text(TAtlasOwnTileTextId.EmptyProject);
  end
  else
  begin
    Result := TAtlasOwnTileStrings.Fmt(TAtlasOwnTileTextId.Empty, [ATile.Connection]);
  end;
end;

{ TAtlasOwnTileLines }

class function TAtlasOwnTileLines.KindText(AKind: TAtlasOwnTileKind): string;
begin
  Result := TAtlasOwnTileStrings.Text(cKindTexts[AKind]);
end;

class function TAtlasOwnTileLines.Title(const ATile: TAtlasOwnTile; const AProject: string): string;
begin
  Result := ATile.Title;
  if Result = '' then
  begin
    Result := KindText(ATile.Kind);
  end;
  if (ATile.Kind = TAtlasOwnTileKind.Numbers) and (AProject <> '') then
  begin
    Result := Result + cSeparator + AProject;
  end;
end;

class function TAtlasOwnTileLines.Description(const ATile: TAtlasOwnTile): string;
begin
  Result := TAtlasOwnTileStrings.Text(cDescriptions[ATile.Kind]);
  if ATile.Source = TAtlasOwnTileSource.Team then
  begin
    Result := TAtlasOwnTileStrings.Fmt(TAtlasOwnTileTextId.DescriptionTeam, [Result]);
  end;
end;

class function TAtlasOwnTileLines.QueryNote(const AHits: TAtlasOwnTileHits; ANowUtc: TDateTime;
  const ARules: IAtlasWelcomeContinueRules): string;
var
  mCount: string;
begin
  Result := '';
  if AHits.Phase = TAtlasOwnTilePhase.Loading then
  begin
    Result := TAtlasOwnTileStrings.Text(TAtlasOwnTileTextId.Loading);
  end
  else if ShowsItems(AHits) then
  begin
    mCount := IntToStr(AHits.Total);
    if AHits.More then
    begin
      mCount := mCount + '+';
    end;
    Result := mCount + cSeparator + TAtlasWelcomeAge.Text(AHits.LoadedAt, ANowUtc, ARules);
  end
  else if AHits.Phase = TAtlasOwnTilePhase.Failed then
  begin
    Result := TAtlasOwnTileStrings.Text(TAtlasOwnTileTextId.Failed);
  end;
end;

class function TAtlasOwnTileLines.ShowsItems(const AHits: TAtlasOwnTileHits): Boolean;
begin
  Result := (Length(AHits.Items) > 0) and (AHits.Phase <> TAtlasOwnTilePhase.NoTracker) and
    (AHits.Phase <> TAtlasOwnTilePhase.NoProject);
end;

class function TAtlasOwnTileLines.QueryMessage(const ATile: TAtlasOwnTile; const AHits: TAtlasOwnTileHits;
  ACanEdit: Boolean): TAtlasOwnTileMessage;
begin
  Result := Hint('');
  case AHits.Phase of
    TAtlasOwnTilePhase.Loading:
      if not ShowsItems(AHits) then
      begin
        Result.Text := TAtlasOwnTileStrings.Text(TAtlasOwnTileTextId.Loading);
      end;
    TAtlasOwnTilePhase.Ready:
      if not ShowsItems(AHits) then
      begin
        Result.Text := EmptyText(ATile);
      end;
    TAtlasOwnTilePhase.NoTracker:
      Result.Text := TAtlasOwnTileStrings.Text(TAtlasOwnTileTextId.NoTracker);
    TAtlasOwnTilePhase.NoProject:
      Result.Text := TAtlasOwnTileStrings.Text(TAtlasOwnTileTextId.NoProject);
  else
    Result.Text := TAtlasOwnTileStrings.Fmt(TAtlasOwnTileTextId.CouldNotLoad, [AHits.ErrorText]);
    Result.Failed := True;
    Result.Retry := True;
    Result.Edit := ACanEdit;
  end;
end;

class function TAtlasOwnTileLines.FootText(const AHits: TAtlasOwnTileHits): string;
var
  mMore: Integer;
begin
  Result := '';
  if not ShowsItems(AHits) then
  begin
    Exit;
  end;
  Result := TAtlasOwnTileStrings.Text(TAtlasOwnTileTextId.ClickPreview);
  mMore := AHits.Total - Length(AHits.Items);
  if AHits.More then
  begin
    Result := TAtlasOwnTileStrings.Fmt(TAtlasOwnTileTextId.MoreThan, [mMore]) + cSeparator + Result;
  end
  else if mMore > 0 then
  begin
    Result := TAtlasOwnTileStrings.Fmt(TAtlasOwnTileTextId.More, [mMore]) + cSeparator + Result;
  end;
end;

class function TAtlasOwnTileLines.Cells(const ANumbers: TAtlasOwnTileNumbers): TArray<TAtlasOwnTileNumberCell>;
begin
  Result := nil;
  if ANumbers.Project <> '' then
  begin
    Result := [FindingCell(ANumbers.FindingsKnown, ANumbers.Errors, TAtlasOwnTileTextId.Errors,
      TAtlasOwnTileTone.Failure), FindingCell(ANumbers.FindingsKnown, ANumbers.Warnings, TAtlasOwnTileTextId.Warnings,
      TAtlasOwnTileTone.Warning), TestsCell(ANumbers), TodosCell(ANumbers)];
  end;
end;

class function TAtlasOwnTileLines.Hint(const AText: string): TAtlasOwnTileMessage;
begin
  Result := Default(TAtlasOwnTileMessage);
  Result.Text := AText;
end;

end.
