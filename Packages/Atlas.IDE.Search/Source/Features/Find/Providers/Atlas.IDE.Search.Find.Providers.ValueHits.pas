/// <summary>Atlas-Suche mit dem Schalter „Wert“: Anfrage an den Server, Antwort und Zwischenspeicher.</summary>
/// <remarks>
/// Atlas-Suche mit dem Schalter „Wert“ (#2607, search.value), ohne VCL und Open Tools API: Treffer eines Werts
/// (Zahl, Zeichen, RGB, Farbe, Konstante, konstanter Ausdruck) in allen Schreibweisen. Erkennen und Vergleichen
/// macht der Server (atlas.server.findValue), weil er die Werte der Konstanten aus dem Index kennt; hier nur die
/// Anfrage über die Funktion der Komposition, das Lesen der Antwort und ein kleiner Zwischenspeicher: Leiste,
/// Hervorhebung und Zähler fragen bei jedem Tastendruck und Neuzeichnen mit demselben Text.
/// - Treffer über mehrere Zeilen (ein umbrochener Ausdruck) reichen bis zum Ende der ersten Zeile.
/// - Jeder Treffer trägt seine Schreibweise als Note („hex“, „rgb“, „constant cPanel“) für die Trefferliste.
/// - Threadsicher: Die Suche über Dateien fragt aus ihrem eigenen Thread.</remarks>
unit Atlas.IDE.Search.Find.Providers.ValueHits;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.IDE.Search.Find.Contract;

type
  TAtlasValueAnswer = record
    /// <summary>Der Server hat geantwortet (auch mit einem Fehler).</summary>
    Answered: Boolean;
    /// <summary>Grund, warum die Eingabe kein Wert ist; '' bei einem Wert.</summary>
    Error: string;
    /// <summary>„15790320 ($F0F0F0)“.</summary>
    Display: string;
    Hits: TArray<TAtlasSearchHit>;
    /// <summary>Antwort aus AJson; ALines kürzt Treffer über mehrere Zeilen auf die erste ('' = nicht beantwortet).
    /// </summary>
    class function Parse(const AJson: string; const ALines: TArray<string>): TAtlasValueAnswer; static;
  end;

  TAtlasValueHits = class(TInterfacedObject, IAtlasValueSearch)
  public const
    cCommand = 'atlas.server.findValue';
    /// <summary>Beim Tippen lieber kein Treffer als die IDE aufhalten; der Server rechnet je Text nur
    /// Millisekunden.</summary>
    cTimeoutMs = 2000;
    /// <summary>Zahl der gemerkten Antworten (aktive Datei, Hervorhebung, wenige andere).</summary>
    cCapacity = 8;
  private type
    TEntry = record
      Value: string;
      Text: string;
      WithText: Boolean;
      Answer: TAtlasValueAnswer;
    end;
  private
    FRequest: TAtlasValueRequest;
    FReadSystemColors: TFunc<Boolean>;
    /// <summary>search.valueSystemColors, zuletzt im Hauptthread gelesen: Die Suche über Dateien fragt aus ihrem
    /// eigenen Thread und liest die Einstellungen dort nicht.</summary>
    FSystemColors: Boolean;
    FLock: TObject;
    FEntries: TArray<TEntry>;
    FNext: Integer;
    /// <summary>Antwort aus dem Zwischenspeicher für Wert, Text und AWithText; False ohne passenden Eintrag.</summary>
    function Lookup(const AValue, AText: string; AWithText: Boolean; out AAnswer: TAtlasValueAnswer): Boolean;
    /// <summary>Legt die Antwort AAnswer im Zwischenspeicher ab; der älteste Eintrag wird überschrieben.</summary>
    procedure Store(const AValue, AText: string; AWithText: Boolean; const AAnswer: TAtlasValueAnswer);
    /// <summary>Liest „auch Systemfarben“ neu, wenn der Hauptthread fragt.</summary>
    procedure ReadSystemColors;
    /// <summary>Argumente von atlas.server.findValue: Wert, Systemfarben und mit AWithText der Text.</summary>
    function Arguments(const AValue, AText: string; AWithText: Boolean): TJSONArray;
    /// <summary>Treffer des Werts AValue: aus dem Zwischenspeicher oder per Anfrage an den Server.</summary>
    function Ask(const AValue, AText: string; AWithText: Boolean; const ALines: TArray<string>): TAtlasValueAnswer;
  public
    /// <summary>ARequest darf nil sein (dann nie eine Antwort); ASystemColors liest „auch Systemfarben“
    /// (search.valueSystemColors), nur im Hauptthread gerufen; dort auch anlegen.</summary>
    constructor Create(const ARequest: TAtlasValueRequest; const ASystemColors: TFunc<Boolean>);
    destructor Destroy; override;
    /// <inheritdoc/>
    function FindAll(const ALines: TArray<string>; const AValue: string; const AArea: TAtlasSearchArea):
      TArray<TAtlasSearchHit>;
    /// <inheritdoc/>
    function Check(const AValue: string; out AError: string): TAtlasValueCheck;
    /// <inheritdoc/>
    function Display(const AValue: string): string;
    /// <inheritdoc/>
    procedure Clear;
  end;

implementation

uses
  System.Classes,
  System.Generics.Collections, // Inline-Funktionen von TJSONObject (H2443)
  Atlas.Text.Locked;

{ TAtlasValueAnswer }

class function TAtlasValueAnswer.Parse(const AJson: string; const ALines: TArray<string>): TAtlasValueAnswer;
var
  mRoot: TJSONValue;
  mHits: TJSONArray;
  mItem: TJSONValue;
  mHit: TAtlasSearchHit;
  mEndLine, mEndCharacter: Integer;
begin
  Result := Default(TAtlasValueAnswer);
  mRoot := TJSONObject.ParseJSONValue(AJson);
  try
    if not (mRoot is TJSONObject) then
    begin
      Exit;
    end;
    Result.Answered := True;
    if TJSONObject(mRoot).TryGetValue<string>('error', Result.Error) then
    begin
      Exit;
    end;
    Result.Error := '';
    if not TJSONObject(mRoot).TryGetValue<string>('display', Result.Display) then
    begin
      Result.Display := '';
    end;
    if not TJSONObject(mRoot).TryGetValue<TJSONArray>('hits', mHits) then
    begin
      Exit;
    end;
    for mItem in mHits do
    begin
      if not (mItem is TJSONObject) then
      begin
        Continue;
      end;
      mHit := Default(TAtlasSearchHit);
      mHit.Line := TJSONObject(mItem).GetValue<Integer>('line', 0);
      mHit.Character := TJSONObject(mItem).GetValue<Integer>('character', 0);
      mEndLine := TJSONObject(mItem).GetValue<Integer>('endLine', mHit.Line);
      mEndCharacter := TJSONObject(mItem).GetValue<Integer>('endCharacter', mHit.Character);
      mHit.Note := TJSONObject(mItem).GetValue<string>('form', '');
      if mEndLine = mHit.Line then
      begin
        mHit.Length := mEndCharacter - mHit.Character;
      end
      else if (mHit.Line >= 0) and (mHit.Line <= High(ALines)) then
      begin
        mHit.Length := Length(ALines[mHit.Line]) - mHit.Character;
      end;
      if mHit.Length > 0 then
      begin
        Result.Hits := Result.Hits + [mHit];
      end;
    end;
  finally
    mRoot.Free;
  end;
end;

{ TAtlasValueHits }

constructor TAtlasValueHits.Create(const ARequest: TAtlasValueRequest; const ASystemColors: TFunc<Boolean>);
begin
  inherited Create;
  FRequest := ARequest;
  FReadSystemColors := ASystemColors;
  ReadSystemColors;
  FLock := TAtlasSharedLock.New;
  SetLength(FEntries, cCapacity);
end;

destructor TAtlasValueHits.Destroy;
begin
  FEntries := nil;
  FreeAndNil(FLock);
  inherited;
end;

function TAtlasValueHits.Lookup(const AValue, AText: string; AWithText: Boolean;
  out AAnswer: TAtlasValueAnswer): Boolean;
var
  mEntry: TEntry;
begin
  AAnswer := Default(TAtlasValueAnswer);
  System.TMonitor.Enter(FLock);
  try
    for mEntry in FEntries do
    begin
      if mEntry.Answer.Answered and (mEntry.WithText = AWithText) and (mEntry.Value = AValue) and
        (mEntry.Text = AText) then
      begin
        AAnswer := mEntry.Answer;
        Exit(True);
      end;
    end;
    Result := False;
  finally
    System.TMonitor.Exit(FLock);
  end;
end;

procedure TAtlasValueHits.Store(const AValue, AText: string; AWithText: Boolean; const AAnswer: TAtlasValueAnswer);
begin
  System.TMonitor.Enter(FLock);
  try
    FEntries[FNext].Value := AValue;
    FEntries[FNext].Text := AText;
    FEntries[FNext].WithText := AWithText;
    FEntries[FNext].Answer := AAnswer;
    FNext := (FNext + 1) mod cCapacity;
  finally
    System.TMonitor.Exit(FLock);
  end;
end;

procedure TAtlasValueHits.ReadSystemColors;
begin
  if Assigned(FReadSystemColors) and (TThread.CurrentThread.ThreadID = MainThreadID) then
  begin
    FSystemColors := FReadSystemColors();
  end;
end;

function TAtlasValueHits.Arguments(const AValue, AText: string; AWithText: Boolean): TJSONArray;
var
  mArgument: TJSONObject;
begin
  ReadSystemColors;
  mArgument := TJSONObject.Create;
  mArgument.AddPair('value', AValue);
  mArgument.AddPair('systemColors', TJSONBool.Create(FSystemColors));
  if AWithText then
  begin
    mArgument.AddPair('text', AText);
  end;
  Result := TJSONArray.Create;
  Result.AddElement(mArgument);
end;

function TAtlasValueHits.Ask(const AValue, AText: string; AWithText: Boolean;
  const ALines: TArray<string>): TAtlasValueAnswer;
var
  mJson: string;
begin
  if Lookup(AValue, AText, AWithText, Result) then
  begin
    Exit;
  end;
  mJson := '';
  if Assigned(FRequest) then
  begin
    mJson := FRequest(cCommand, Arguments(AValue, AText, AWithText), cTimeoutMs);
  end;
  Result := TAtlasValueAnswer.Parse(mJson, ALines);
  // Ohne Antwort (Server startet noch) nicht merken: Der nächste Tastendruck fragt erneut.
  if Result.Answered then
  begin
    Store(AValue, AText, AWithText, Result);
  end;
end;

function TAtlasValueHits.FindAll(const ALines: TArray<string>; const AValue: string;
  const AArea: TAtlasSearchArea): TArray<TAtlasSearchHit>;
var
  mAnswer: TAtlasValueAnswer;
  mHit: TAtlasSearchHit;
begin
  Result := nil;
  if Trim(AValue) = '' then
  begin
    Exit;
  end;
  mAnswer := Ask(Trim(AValue), string.Join(#10, ALines), True, ALines);
  for mHit in mAnswer.Hits do
  begin
    if AArea.Covers(mHit.StartPos, mHit.StopPos) then
    begin
      Result := Result + [mHit];
    end;
  end;
end;

function TAtlasValueHits.Check(const AValue: string; out AError: string): TAtlasValueCheck;
var
  mAnswer: TAtlasValueAnswer;
begin
  AError := '';
  if Trim(AValue) = '' then
  begin
    Exit(TAtlasValueCheck.Valid);
  end;
  mAnswer := Ask(Trim(AValue), '', False, nil);
  if not mAnswer.Answered then
  begin
    Result := TAtlasValueCheck.NoServer;
  end
  else if mAnswer.Error <> '' then
  begin
    AError := mAnswer.Error;
    Result := TAtlasValueCheck.Invalid;
  end
  else
  begin
    Result := TAtlasValueCheck.Valid;
  end;
end;

function TAtlasValueHits.Display(const AValue: string): string;
var
  mAnswer: TAtlasValueAnswer;
begin
  Result := '';
  if Trim(AValue) <> '' then
  begin
    mAnswer := Ask(Trim(AValue), '', False, nil);
    Result := mAnswer.Display;
  end;
end;

procedure TAtlasValueHits.Clear;
begin
  System.TMonitor.Enter(FLock);
  try
    FEntries := nil;
    SetLength(FEntries, cCapacity);
    FNext := 0;
  finally
    System.TMonitor.Exit(FLock);
  end;
end;

end.
