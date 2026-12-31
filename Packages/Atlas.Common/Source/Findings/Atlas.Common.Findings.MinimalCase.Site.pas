/// <summary>Stelle einer Compilermeldung im Minimalfall (#3933): Steht sie nach einem Schritt des Verkleinerns noch
/// unverändert da?</summary>
/// <remarks>
/// Zu einer Regellücke gibt es keine Regel, die anschlägt; ob der Compiler die Meldung im Fall noch bringt, weiß erst
/// ein Bau. Der Minimalfall behält deshalb die Stelle: die innerste Routine um die Zeile der Meldung, außerhalb einer
/// Routine die Zeile. Verglichen werden die Token ohne Kommentare und Bereiche ({$REGION}); der Inhalt von
/// Zeichenketten zählt nicht, auch nicht in Direktiven.
/// Umbenannte Bezeichner, Bedingungssymbole und Dateinamen (Neutralisieren) gelten als unverändert, solange sich die
/// Zahl der Token im ganzen Text nicht ändert: Sonst hielte eine gleich gebaute andere Zeile für die der Meldung her.
/// Ein Unit-Name mit Punkten hinter unit und uses zählt deshalb als ein Token, das Neutralisieren macht daraus einen
/// Namen.</remarks>
unit Atlas.Common.Findings.MinimalCase.Site;

interface

type
  /// <summary>Token des Vergleichs.</summary>
  TMinimalCaseSitePart = record
    /// <summary>Text klein geschrieben; eine Zeichenkette als Platzhalter.</summary>
    Text: string;
    /// <summary>Text mit Platzhaltern statt der Namen: gleich, wenn sich zwei Token nur im Namen unterscheiden.
    /// </summary>
    Shape: string;
    IsName: Boolean;
    /// <summary>Zeile ab 0.</summary>
    Line: Integer;
  end;

  TMinimalCaseSite = class
  private
    /// <summary>Token der Stelle im letzten Stand.</summary>
    FParts: TArray<TMinimalCaseSitePart>;
    /// <summary>Erstes Token der Stelle und Zahl der Token im letzten Stand.</summary>
    FStart: Integer;
    FCount: Integer;
    /// <summary>Token der Zeile der Meldung innerhalb der Stelle.</summary>
    FOffset: Integer;
    FLine: Integer;
    /// <summary>Nimmt die Token der Zeilen AFirst bis ALast aus AParts als Stelle.</summary>
    procedure Take(const AParts: TArray<TMinimalCaseSitePart>; AFirst, ALast: Integer);
    /// <summary>Steht ab AStart in AParts die Stelle? Mit ARenamed darf jeder Name ein anderer sein.</summary>
    function IsAt(const AParts: TArray<TMinimalCaseSitePart>; AStart: Integer; ARenamed: Boolean): Boolean;
    /// <summary>Erstes Token der Stelle in AParts; -1, wenn sie nicht unverändert dasteht.</summary>
    function Find(const AParts: TArray<TMinimalCaseSitePart>): Integer;
  public
    /// <summary>Stelle der Meldung in Zeile ALine (ab 0) von AText.</summary>
    constructor Create(const AText: string; ALine: Integer);
    /// <summary>Steht die Stelle unverändert in AText, einer Fassung nach dem letzten Stand? False auch, wenn die Zeile
    /// der Meldung außerhalb einer Routine keinen Quelltext hat.</summary>
    function Holds(const AText: string): Boolean;
    /// <summary>AText, für den Holds galt, ist der neue Stand.</summary>
    procedure Accept(const AText: string);
    /// <summary>Zeile der Meldung (ab 0) im letzten Stand.</summary>
    property Line: Integer read FLine;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.Lexer,
  Atlas.Common.Findings.Internals.MinimalCase.Directives,
  Atlas.Common.Findings.Internals.MinimalCase.Neutralizer,
  Atlas.Common.Findings.Contract.Scopes,
  Atlas.Common.Findings.Scopes;

const
  // Platzhalter für Zeichenketten und Bezeichner; kein Token heißt so.
  cStringPart = #1;
  cNamePart = #2;

/// <summary>Token des Vergleichs zu AToken; False, wenn es nicht zählt (Kommentar, Bereich).</summary>
function ReadPart(const AToken: TPascalToken; out APart: TMinimalCaseSitePart): Boolean;
var
  mDirective: string;
begin
  Result := (AToken.Kind <> TPascalTokenKind.Comment) and not TMinimalCaseNeutralizer.IsRegion(AToken.Text);
  APart.Text := LowerCase(AToken.Text);
  APart.IsName := AToken.Kind = TPascalTokenKind.Identifier;
  APart.Line := AToken.StartPos.Line;
  APart.Shape := '';
  if AToken.Kind in [TPascalTokenKind.StringLiteral, TPascalTokenKind.CharLiteral] then
  begin
    APart.Text := cStringPart;
  end
  else if AToken.Kind = TPascalTokenKind.Directive then
  begin
    mDirective := TMinimalCaseNeutralizer.ScrubDirective(AToken.Text);
    APart.Text := LowerCase(mDirective);
    APart.Shape := LowerCase(TMinimalCaseDirectives.Masked(mDirective));
  end
  else if APart.IsName then
  begin
    APart.Shape := cNamePart;
  end;
  if APart.Shape = '' then
  begin
    APart.Shape := APart.Text;
  end;
end;

/// <summary>Token von AText, die zählen; Zeichenketten und Zeichenkonstanten hintereinander sind eines, ebenso ein
/// Unit-Name mit Punkten hinter unit und uses.</summary>
function PartsOf(const AText: string): TArray<TMinimalCaseSitePart>;
var
  mParts: TList<TMinimalCaseSitePart>;
  mTokens: TArray<TPascalToken>;
  mPart: TMinimalCaseSitePart;
  mIndex, mLast: Integer;
  mUnitNames: Boolean;
begin
  mTokens := TPascalLexer.Tokenize(AText);
  mUnitNames := False;
  mParts := TList<TMinimalCaseSitePart>.Create;
  try
    mIndex := 0;
    while mIndex < Length(mTokens) do
    begin
      mUnitNames := mTokens[mIndex].IsKeyword('unit') or mTokens[mIndex].IsKeyword('uses') or
        (mUnitNames and not mTokens[mIndex].IsSymbol(';'));
      mLast := mIndex;
      if ReadPart(mTokens[mIndex], mPart) then
      begin
        if mUnitNames and mPart.IsName then
        begin
          mLast := TMinimalCaseNeutralizer.UnitNameEnd(mTokens, mIndex);
          mPart.Text := LowerCase(Copy(AText, mTokens[mIndex].Offset + 1,
            mTokens[mLast].Offset + Length(mTokens[mLast].Text) - mTokens[mIndex].Offset));
        end;
        if (mPart.Text <> cStringPart) or (mParts.Count = 0) or (mParts.Last.Text <> cStringPart) then
        begin
          mParts.Add(mPart);
        end;
      end;
      mIndex := mLast + 1;
    end;
    Result := mParts.ToArray;
  finally
    mParts.Free;
  end;
end;

{ TMinimalCaseSite }

constructor TMinimalCaseSite.Create(const AText: string; ALine: Integer);
var
  mScope: TFindingScope;
  mFirst, mLast: Integer;
begin
  inherited Create;
  FLine := ALine;
  mFirst := ALine;
  mLast := ALine;
  // Baumreihenfolge: Die innerste Routine um die Zeile kommt zuletzt.
  for mScope in TFindingScopeReader.FromText(AText).Routines do
  begin
    if (mScope.FirstLine <= ALine) and (mScope.LastLine >= ALine) then
    begin
      mFirst := mScope.FirstLine;
      mLast := mScope.LastLine;
    end;
  end;
  Take(PartsOf(AText), mFirst, mLast);
end;

procedure TMinimalCaseSite.Take(const AParts: TArray<TMinimalCaseSitePart>; AFirst, ALast: Integer);
var
  mEnd: Integer;
begin
  FCount := Length(AParts);
  FStart := 0;
  while (FStart < FCount) and (AParts[FStart].Line < AFirst) do
  begin
    Inc(FStart);
  end;
  mEnd := FStart;
  FOffset := 0;
  while (mEnd < FCount) and (AParts[mEnd].Line <= ALast) do
  begin
    if AParts[mEnd].Line < FLine then
    begin
      Inc(FOffset);
    end;
    Inc(mEnd);
  end;
  FParts := Copy(AParts, FStart, mEnd - FStart);
end;

function TMinimalCaseSite.IsAt(const AParts: TArray<TMinimalCaseSitePart>; AStart: Integer;
  ARenamed: Boolean): Boolean;
var
  mIndex: Integer;
begin
  if AStart + Length(FParts) > Length(AParts) then
  begin
    Exit(False);
  end;
  for mIndex := 0 to High(FParts) do
  begin
    if (AParts[AStart + mIndex].Text <> FParts[mIndex].Text) and
      not (ARenamed and (AParts[AStart + mIndex].Shape = FParts[mIndex].Shape)) then
    begin
      Exit(False);
    end;
  end;
  Result := True;
end;

function TMinimalCaseSite.Find(const AParts: TArray<TMinimalCaseSitePart>): Integer;
var
  mStart: Integer;
begin
  Result := -1;
  if FParts = nil then
  begin
    Exit;
  end;
  // Umbenannt, sonst unverändert: dieselbe Stelle an demselben Platz.
  if (Length(AParts) = FCount) and IsAt(AParts, FStart, True) then
  begin
    Exit(FStart);
  end;
  for mStart := 0 to Length(AParts) - Length(FParts) do
  begin
    if IsAt(AParts, mStart, False) then
    begin
      Exit(mStart);
    end;
  end;
end;

function TMinimalCaseSite.Holds(const AText: string): Boolean;
begin
  Result := Find(PartsOf(AText)) >= 0;
end;

procedure TMinimalCaseSite.Accept(const AText: string);
var
  mParts: TArray<TMinimalCaseSitePart>;
  mStart: Integer;
begin
  mParts := PartsOf(AText);
  mStart := Find(mParts);
  if mStart < 0 then
  begin
    Exit;
  end;
  FStart := mStart;
  FCount := Length(mParts);
  FParts := Copy(mParts, mStart, Length(FParts));
  if FOffset < Length(FParts) then
  begin
    FLine := FParts[FOffset].Line;
  end;
end;

end.
