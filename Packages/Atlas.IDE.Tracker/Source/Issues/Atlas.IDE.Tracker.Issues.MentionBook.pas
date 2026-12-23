/// <summary>Nennungen offener Issues eines Trackers, nachgeschlagen je Unit und Kopfzeile.</summary>
/// <remarks>
/// Stand der Auswertung für Leiste, Marken und Ergebnisliste (#2139): einmal
/// aus den Issues und ihren Nennungen gebaut, danach nur noch gelesen. Der
/// Editor fragt beim Zeichnen je Zeile; KeysAt liest deshalb nur diese Zeile
/// (Atlas.IDE.Tracker.Issues.MentionHeads) und schlägt in einer Tabelle nach.
/// Eine Methode oder Klasse trägt ihre Issues ab der eingestellten Genauigkeit.
/// Die Zeile „unit …“ trägt nur bei der Genauigkeit „unit“ alle Issues, die
/// keine Methode oder Klasse nennen.</remarks>
unit Atlas.IDE.Tracker.Issues.MentionBook;

interface

uses
  System.Generics.Collections,
  Atlas.IDE.Tracker.Issues.Contract.Mentions,
  Atlas.IDE.Tracker.Issues.Mentions;

type
  /// <summary>Nennungen je Unit; unveränderlich nach Create.</summary>
  TAtlasMentionBook = class(TInterfacedObject, IAtlasMentionBook)
  public const
    /// <summary>So viele Issues nennt die Leiste.</summary>
    cMaxBarIssues = 3;
    /// <summary>Höchstlänge eines Titels in der Leiste.</summary>
    cMaxBarTitle = 40;
  strict private
    /// <summary>Titel je Kennung.</summary>
    FTitles: TDictionary<string, string>;
    /// <summary>Nennungen je Unit in Kleinschreibung.</summary>
    FUnits: TObjectDictionary<string, TList<TAtlasIssueMention>>;
    /// <summary>Datei je genannter Unit in Kleinschreibung, mit „/“; '' unbekannt.</summary>
    FFiles: TDictionary<string, string>;
    /// <summary>Zeitpunkt des Abrufs (UTC).</summary>
    FFetched: TDateTime;
    /// <summary>Kennungen der Nennungen von AUnitName mit dem Symbol ASymbol ab AMinimum; jede einmal.</summary>
    function KeysOfSymbol(const AUnitName, ASymbol: string; AMinimum: TAtlasMentionPrecision): TArray<string>;
  public
    /// <summary>Buch über AIssues und ihre Nennungen AMentions; AIndex nennt die Dateien der Units (nil = unbekannt)
    /// und wird nur hier gelesen. AFetched: Abruf der Issues (UTC).</summary>
    constructor Create(const AIssues: TArray<TAtlasIssueText>; const AMentions: TArray<TAtlasIssueMention>;
      AIndex: TAtlasMentionIndex; AFetched: TDateTime);
    /// <summary>Gibt die Tabellen frei.</summary>
    destructor Destroy; override;
    /// <summary>Name der Unit zur Datei („/“ oder „\“); '' für alles außer .pas.</summary>
    class function NameOf(const AFileName: string): string; static;
    /// <inheritdoc/>
    function Fetched: TDateTime;
    /// <inheritdoc/>
    function UnitOf(const AFileName: string): string;
    /// <inheritdoc/>
    function KeysOf(const AUnitName: string): TArray<string>;
    /// <inheritdoc/>
    function KeysAt(const AUnitName, ALine: string; AMinimum: TAtlasMentionPrecision): TArray<string>;
    /// <inheritdoc/>
    function PlacesOf(const AUnitName, AKey: string): TArray<TAtlasIssueMention>;
    /// <inheritdoc/>
    function TitleOf(const AKey: string): string;
    /// <inheritdoc/>
    function BarOf(const AUnitName: string; out ABar: TAtlasMentionBar): Boolean;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.Lines,
  Atlas.IDE.Tracker.Issues.MentionHeads;

const
  /// <summary>Trenner der Issues in der Leiste.</summary>
  cSeparator = ' · ';
  /// <summary>Zeichen für weitere Issues in der Leiste.</summary>
  cMore = '…';

/// <summary>AFileName zum Vergleichen: klein, mit „/“.</summary>
function FileKey(const AFileName: string): string;
begin
  Result := AnsiLowerCase(AFileName.Replace('\', '/'));
end;

{ TAtlasMentionBook }

constructor TAtlasMentionBook.Create(const AIssues: TArray<TAtlasIssueText>;
  const AMentions: TArray<TAtlasIssueMention>; AIndex: TAtlasMentionIndex; AFetched: TDateTime);
var
  mIssue: TAtlasIssueText;
  mMention: TAtlasIssueMention;
  mList: TList<TAtlasIssueMention>;
  mKey: string;
begin
  inherited Create;
  FFetched := AFetched;
  FTitles := TDictionary<string, string>.Create;
  FFiles := TDictionary<string, string>.Create;
  FUnits := TObjectDictionary<string, TList<TAtlasIssueMention>>.Create([doOwnsValues]);
  for mIssue in AIssues do
  begin
    FTitles.AddOrSetValue(mIssue.Key, mIssue.Title);
  end;
  for mMention in AMentions do
  begin
    mKey := AnsiLowerCase(mMention.UnitName);
    if not FUnits.TryGetValue(mKey, mList) then
    begin
      mList := TList<TAtlasIssueMention>.Create;
      FUnits.Add(mKey, mList);
      if AIndex <> nil then
      begin
        FFiles.Add(mKey, FileKey(AIndex.FileOf(mMention.UnitName)));
      end;
    end;
    mList.Add(mMention);
  end;
end;

destructor TAtlasMentionBook.Destroy;
begin
  FUnits.Free;
  FFiles.Free;
  FTitles.Free;
  inherited Destroy;
end;

class function TAtlasMentionBook.NameOf(const AFileName: string): string;
begin
  Result := '';
  if SameText(ExtractFileExt(AFileName), '.pas') then
  begin
    // Nicht ExtractFileName: Unter Windows trennt es nicht an „/“.
    Result := ChangeFileExt(AFileName.Substring(FileKey(AFileName).LastIndexOf('/') + 1), '');
  end;
end;

function TAtlasMentionBook.Fetched: TDateTime;
begin
  Result := FFetched;
end;

function TAtlasMentionBook.UnitOf(const AFileName: string): string;
var
  mKnown: string;
begin
  Result := NameOf(AFileName);
  if FFiles.TryGetValue(AnsiLowerCase(Result), mKnown) and (mKnown <> '') and (mKnown <> FileKey(AFileName)) then
  begin
    Result := '';
  end;
end;

function TAtlasMentionBook.KeysOf(const AUnitName: string): TArray<string>;
var
  mList: TList<TAtlasIssueMention>;
begin
  Result := nil;
  if FUnits.TryGetValue(AnsiLowerCase(AUnitName), mList) then
  begin
    Result := TAtlasIssueMentions.IssueKeys(mList.ToArray);
  end;
end;

function TAtlasMentionBook.KeysOfSymbol(const AUnitName, ASymbol: string;
  AMinimum: TAtlasMentionPrecision): TArray<string>;
var
  mList, mFound: TList<TAtlasIssueMention>;
  mMention: TAtlasIssueMention;
begin
  Result := nil;
  if not FUnits.TryGetValue(AnsiLowerCase(AUnitName), mList) then
  begin
    Exit;
  end;
  mFound := TList<TAtlasIssueMention>.Create;
  try
    for mMention in mList do
    begin
      if SameText(mMention.Symbol, ASymbol) and (TAtlasIssueMentions.PrecisionOf(mMention.Kind) >= AMinimum) then
      begin
        mFound.Add(mMention);
      end;
    end;
    if mFound.Count > 0 then
    begin
      Result := TAtlasIssueMentions.IssueKeys(mFound.ToArray);
    end;
  finally
    mFound.Free;
  end;
end;

function TAtlasMentionBook.KeysAt(const AUnitName, ALine: string; AMinimum: TAtlasMentionPrecision): TArray<string>;
var
  mSymbol: string;
begin
  Result := nil;
  mSymbol := TAtlasMentionHeads.SymbolOf(ALine);
  if (mSymbol <> '') or
    ((AMinimum = TAtlasMentionPrecision.UnitName) and TAtlasMentionHeads.IsUnitHead(ALine, AUnitName)) then
  begin
    Result := KeysOfSymbol(AUnitName, mSymbol, AMinimum);
  end;
end;

function TAtlasMentionBook.PlacesOf(const AUnitName, AKey: string): TArray<TAtlasIssueMention>;
var
  mList: TList<TAtlasIssueMention>;
  mMention: TAtlasIssueMention;
begin
  Result := nil;
  if not FUnits.TryGetValue(AnsiLowerCase(AUnitName), mList) then
  begin
    Exit;
  end;
  for mMention in mList do
  begin
    if SameText(mMention.IssueKey, AKey) then
    begin
      Result := Result + [mMention];
    end;
  end;
end;

function TAtlasMentionBook.TitleOf(const AKey: string): string;
begin
  if not FTitles.TryGetValue(AKey, Result) then
  begin
    Result := '';
  end;
end;

function TAtlasMentionBook.BarOf(const AUnitName: string; out ABar: TAtlasMentionBar): Boolean;
var
  mKeys, mParts: TArray<string>;
  mIndex: Integer;
begin
  mKeys := KeysOf(AUnitName);
  ABar := Default(TAtlasMentionBar);
  ABar.Count := Length(mKeys);
  Result := ABar.Count > 0;
  mParts := Copy(mKeys, 0, cMaxBarIssues);
  for mIndex := 0 to High(mParts) do
  begin
    mParts[mIndex] := Trim(mParts[mIndex] + ' ' + TTextLines.ShortLine(TitleOf(mParts[mIndex]), cMaxBarTitle));
  end;
  if ABar.Count > cMaxBarIssues then
  begin
    mParts := mParts + [cMore];
  end;
  ABar.List := string.Join(cSeparator, mParts);
end;

end.
