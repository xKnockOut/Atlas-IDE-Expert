/// <summary>Darstellung der Karten im Board: Person, Kürzel, Stufe der Priorität und Karten einer Spalte, ohne Fenster
/// prüfbar.</summary>
/// <remarks>
/// Darstellung der Karten im Board: zuständige Person (#2455), Kürzel, Stufe der Priorität, Karten einer Spalte (ohne
/// Fenster prüfbar).</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.BoardCards;

interface

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Board;

type
  TAtlasBoardCards = class
  public const
    /// <summary>Schmaler als so viele Pixel (bei 96 dpi): Spalten untereinander als einklappbare Gruppen.</summary>
    cNarrowWidth = 360;
    /// <summary>Rand der Karte links (samt Farbbalken der Priorität) und rechts bis zum Text, Pixel.</summary>
    cTextLeft = 10;
    cTextRight = 6;
    /// <summary>Stufen von PriorityLevel; 0 ist unbekannt.</summary>
    cPriorityLow = 1;
    cPriorityNormal = 2;
    cPriorityHigh = 3;
    cPriorityCritical = 4;
  public
    /// <summary>Kürzel aus einem Namen wie im Kreis einer Person (TAtlasAvatarLook.Initials): "Marco Bähring" →
    /// "MB", "anna" → "AN"; '' ohne Namen.</summary>
    class function Initials(const AName: string): string; static;
    /// <summary>Zuständige Person der Karte ACard (#2455) aus Anzeigename, erstem Anmeldenamen und Bild; False ohne
    /// Zuständigen.</summary>
    class function TryPerson(const ACard: TAtlasBoardCard; out APerson: TAtlasTrackerUser): Boolean; static;
    /// <summary>Stufe der Priorität aus dem Namen: 4 kritisch, 3 hoch, 2 normal, 1 niedrig, 0 unbekannt (deutsche
    /// und englische Werte von YouTrack und GitHub).</summary>
    class function PriorityLevel(const APriority: string): Integer; static;
    /// <summary>Aus AVisible die Karten der Spalte AColumn (-1 = ohne Spalte).</summary>
    class function ColumnCards(const ASnapshot: TAtlasBoardSnapshot; const AVisible: TArray<Integer>;
      AColumn: Integer): TArray<Integer>; static;
  end;

implementation

uses
  System.StrUtils,
  Atlas.IDE.Tracker.Issues.Hosting.AvatarLook;

{ TAtlasBoardCards }

class function TAtlasBoardCards.Initials(const AName: string): string;
begin
  Result := '';
  if Trim(AName) <> '' then
  begin
    Result := TAtlasAvatarLook.Initials(TAtlasTrackerUser.Create('', AName));
  end;
end;

class function TAtlasBoardCards.TryPerson(const ACard: TAtlasBoardCard; out APerson: TAtlasTrackerUser): Boolean;
var
  mLogin: string;
begin
  mLogin := '';
  if Length(ACard.Logins) > 0 then
  begin
    mLogin := ACard.Logins[0];
  end;
  APerson := TAtlasTrackerUser.Create(mLogin, ACard.Assignee);
  APerson.Avatar := ACard.Avatar;
  Result := (APerson.Login <> '') or (APerson.Name <> '');
end;

class function TAtlasBoardCards.PriorityLevel(const APriority: string): Integer;
var
  mName: string;
begin
  mName := Trim(APriority);
  // GitHub-Projekte: "P0" … "P3"; Labels "priority:high".
  if Pos(':', mName) > 0 then
  begin
    mName := Trim(Copy(mName, Pos(':', mName) + 1, MaxInt));
  end;
  if MatchText(mName, ['Show-stopper', 'Critical', 'Kritisch', 'Blocker', 'Urgent', 'Dringend', 'P0']) then
  begin
    Result := cPriorityCritical;
  end
  else if MatchText(mName, ['Major', 'High', 'Hoch', 'Wichtig', 'P1']) then
  begin
    Result := cPriorityHigh;
  end
  else if MatchText(mName, ['Normal', 'Medium', 'Mittel', 'P2']) then
  begin
    Result := cPriorityNormal;
  end
  else if MatchText(mName, ['Minor', 'Low', 'Niedrig', 'Gering', 'Trivial', 'P3', 'P4']) then
  begin
    Result := cPriorityLow;
  end
  else
  begin
    Result := 0;
  end;
end;

class function TAtlasBoardCards.ColumnCards(const ASnapshot: TAtlasBoardSnapshot; const AVisible: TArray<Integer>;
  AColumn: Integer): TArray<Integer>;
var
  mCard: Integer;
begin
  Result := nil;
  for mCard in AVisible do
  begin
    if ASnapshot.CardColumn(mCard) = AColumn then
    begin
      Result := Result + [mCard];
    end;
  end;
end;

end.
