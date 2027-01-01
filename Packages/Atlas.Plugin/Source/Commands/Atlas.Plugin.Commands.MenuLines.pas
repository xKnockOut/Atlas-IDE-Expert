/// <summary>Name eines Untermenüs mit Zahl und Trennlinien nur zwischen sichtbaren Einträgen.</summary>
/// <remarks>
/// Hilfen für Menüs, deren Einträge sich nach der Lage ein- und ausblenden (Kontextmenü „Atlas“ im Editor): die Zahl
/// am Namen eines Untermenüs und die Trennlinien, weil ausgeblendete Einträge sonst doppelte Linien hinterlassen.
/// Ohne VCL und Open Tools API.</remarks>
unit Atlas.Plugin.Commands.MenuLines;

interface

type
  TAtlasMenuLines = record
  public
    /// <summary>Name eines Untermenüs mit Zahl, etwa „Befunde (3)“; ACount 0 = nur der Name.</summary>
    class function CountedCaption(const ACaption: string; ACount: Integer): string; static;
    /// <summary>Sichtbarkeit einer Liste von Einträgen (AIsLine = Trennlinie): Befehle behalten AVisible, eine
    /// Trennlinie erscheint nur zwischen zwei sichtbaren Befehlen und nie doppelt.</summary>
    class function Separators(const AIsLine, AVisible: TArray<Boolean>): TArray<Boolean>; static;
    /// <summary>Hat der Eintrag mindestens einen sichtbaren Befehl unter sich? AParents nennt je Eintrag den
    /// übergeordneten (-1 = keiner), AShown, ob er ein sichtbarer Befehl ist.</summary>
    class function HasShownChild(const AParents: TArray<Integer>; const AShown: TArray<Boolean>): TArray<Boolean>;
      static;
  end;

implementation

uses
  System.SysUtils;

{ TAtlasMenuLines }

class function TAtlasMenuLines.CountedCaption(const ACaption: string; ACount: Integer): string;
begin
  Result := ACaption;
  if ACount > 0 then
  begin
    Result := Format('%s (%d)', [ACaption, ACount]);
  end;
end;

class function TAtlasMenuLines.Separators(const AIsLine, AVisible: TArray<Boolean>): TArray<Boolean>;
var
  mIndex, mPending: Integer;
  mSeen: Boolean;
begin
  SetLength(Result, Length(AIsLine));
  mPending := -1;
  mSeen := False;
  for mIndex := 0 to High(AIsLine) do
  begin
    Result[mIndex] := False;
    if AIsLine[mIndex] then
    begin
      if mSeen then
      begin
        mPending := mIndex;
      end;
      Continue;
    end;
    Result[mIndex] := (mIndex <= High(AVisible)) and AVisible[mIndex];
    if Result[mIndex] then
    begin
      if mPending >= 0 then
      begin
        Result[mPending] := True;
      end;
      mPending := -1;
      mSeen := True;
    end;
  end;
end;

class function TAtlasMenuLines.HasShownChild(const AParents: TArray<Integer>;
  const AShown: TArray<Boolean>): TArray<Boolean>;
var
  mIndex, mParent: Integer;
begin
  Result := nil;
  SetLength(Result, Length(AParents));
  for mIndex := 0 to High(AParents) do
  begin
    mParent := AParents[mIndex];
    if (mParent >= 0) and AShown[mIndex] then
    begin
      Result[mParent] := True;
    end;
  end;
end;

end.
