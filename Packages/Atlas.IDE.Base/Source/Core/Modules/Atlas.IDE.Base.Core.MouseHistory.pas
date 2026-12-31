/// <summary>Atlas-Fenster mit eigenem Verlauf: die Zurück- und Vor-Taste der Maus blättert in ihnen statt im
/// Code.</summary>
/// <remarks>
/// Atlas-Fenster mit eigenem Verlauf (#1889): Module melden hier einen Haken an
/// (Vertrag Atlas.IDE.Base.Foundation.MouseHistory), damit die Zurück-/Vor-Taste
/// der Maus in ihnen deren Verlauf blättert statt im Code. Base fragt die
/// Angemeldeten der Reihe nach mit dem Fenster unter der Maus; wer True
/// antwortet, hat die Taste übernommen. Die Anmeldung aus Provide gehört dem Scope des
/// Moduls, das sie beim Stoppen löst (Modulregeln 3 und 4). Nur im Hauptthread.</remarks>
unit Atlas.IDE.Base.Core.MouseHistory;

interface

uses
  Atlas.Plugin.Registration.Contract,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Foundation.MouseHistory;

type
  TAtlasMouseHistory = class
  private class var
    FHandlers: TArray<TAtlasMouseHistoryHandler>;
  private
    /// <summary>AHandler auf den ersten freien Platz setzen; Ergebnis für Unregister.</summary>
    class function Register(const AHandler: TAtlasMouseHistoryHandler): Integer; static;
    /// <summary>Platz AId freigeben; freie Plätze am Ende fallen weg.</summary>
    class procedure Unregister(AId: Integer); static;
  public
    /// <summary>Fenster mit eigenem Verlauf anmelden; die Anmeldung gehört AScope, Lösen gibt den Platz frei.
    /// </summary>
    class function Provide(const AScope: IAtlasModuleScope;
      const AHandler: TAtlasMouseHistoryHandler): IAtlasRegistration; static;
    /// <summary>Hat ein angemeldetes Fenster die Taste übernommen?</summary>
    class function Route(AWindow: THandle; AForward: Boolean): Boolean; static;
  end;

implementation

uses
  Atlas.IDE.Base.Core.Modules.Hook;

{ TAtlasMouseHistory }

class function TAtlasMouseHistory.Provide(const AScope: IAtlasModuleScope;
  const AHandler: TAtlasMouseHistoryHandler): IAtlasRegistration;
var
  mId: Integer;
begin
  mId := Register(AHandler);
  Result := TAtlasModuleHook.Own(AScope,
    procedure
    begin
      Unregister(mId);
    end);
end;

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
