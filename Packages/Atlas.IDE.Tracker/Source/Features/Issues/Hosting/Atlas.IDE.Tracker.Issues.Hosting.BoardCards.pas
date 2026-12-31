/// <summary>Darstellung der Karten im Board: zuständige Person (#2455), Kürzel und Karten einer Spalte, ohne Fenster
/// prüfbar.</summary>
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
  public
    /// <summary>Kürzel aus einem Namen wie im Kreis einer Person (TAtlasAvatarLook.Initials): "Marco Bähring" →
    /// "MB", "anna" → "AN"; '' ohne Namen.</summary>
    class function Initials(const AName: string): string; static;
    /// <summary>Zuständige Person der Karte ACard (#2455) aus Anzeigename, erstem Anmeldenamen und Bild; False ohne
    /// Zuständigen.</summary>
    class function TryPerson(const ACard: TAtlasBoardCard; out APerson: TAtlasTrackerUser): Boolean; static;
    /// <summary>Aus AVisible die Karten der Spalte AColumn (-1 = ohne Spalte).</summary>
    class function ColumnCards(const ASnapshot: TAtlasBoardSnapshot; const AVisible: TArray<Integer>;
      AColumn: Integer): TArray<Integer>; static;
  end;

implementation

uses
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
