/// <summary>Atlas-Fenster mit eigenem Verlauf: die Zurück- und Vor-Taste der Maus blättert in ihnen statt im
/// Code.</summary>
/// <remarks>
/// Atlas-Fenster mit eigenem Verlauf (#1889): Module melden hier einen Haken an
/// (Vertrag Atlas.IDE.Base.Foundation.MouseHistory), damit die Zurück-/Vor-Taste
/// der Maus in ihnen deren Verlauf blättert statt im Code. Base fragt die
/// Angemeldeten der Reihe nach mit dem Fenster unter der Maus; wer True
/// antwortet, hat die Taste übernommen. Abmelden mit der Nummer aus Register beim
/// Stoppen (Modulregel 3). Nur im Hauptthread.</remarks>
unit Atlas.IDE.Base.Core.MouseHistory;

interface

uses
  Atlas.IDE.Base.Foundation.MouseHistory;

type
  TAtlasMouseHistory = class
  private class var
    FHandlers: TArray<TAtlasMouseHistoryHandler>;
  public
    /// <summary>Fenster mit eigenem Verlauf anmelden; Ergebnis für Unregister.</summary>
    class function Register(const AHandler: TAtlasMouseHistoryHandler): Integer; static;
    /// <summary>Platz AId freigeben; freie Plätze am Ende fallen weg.</summary>
    class procedure Unregister(AId: Integer); static;
    /// <summary>Hat ein angemeldetes Fenster die Taste übernommen?</summary>
    class function Route(AWindow: THandle; AForward: Boolean): Boolean; static;
  end;

implementation

{ TAtlasMouseHistory }

class function TAtlasMouseHistory.Register(const AHandler: TAtlasMouseHistoryHandler): Integer;
begin
  for Result := 0 to High(FHandlers) do
  begin
    if not Assigned(FHandlers[Result]) then
    begin
      FHandlers[Result] := AHandler;
      Exit;
    end;
  end;
  // Nicht FHandlers + [AHandler]: Delphi ruft die Methodenreferenz im Array-Literal auf (E2035).
  Result := Length(FHandlers);
  SetLength(FHandlers, Result + 1);
  FHandlers[Result] := AHandler;
end;

class procedure TAtlasMouseHistory.Unregister(AId: Integer);
var
  mCount: Integer;
begin
  if (AId >= 0) and (AId <= High(FHandlers)) then
  begin
    FHandlers[AId] := nil;
  end;
  // Freie Plätze am Ende abgeben: Nach dem letzten Abmelden hält Base nichts mehr.
  mCount := Length(FHandlers);
  while (mCount > 0) and not Assigned(FHandlers[mCount - 1]) do
  begin
    Dec(mCount);
  end;
  SetLength(FHandlers, mCount);
end;

class function TAtlasMouseHistory.Route(AWindow: THandle; AForward: Boolean): Boolean;
var
  mHandler: TAtlasMouseHistoryHandler;
begin
  for mHandler in FHandlers do
  begin
    if Assigned(mHandler) and mHandler(AWindow, AForward) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

end.
