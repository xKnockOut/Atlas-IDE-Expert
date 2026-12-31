/// <summary>Rechnungen zum Mausrad im Editor, ohne Fenster und Open Tools API.</summary>
/// <remarks>
/// Rechnungen zum Mausrad im Editor (#3412), ohne Fenster und ohne Open Tools API: welche Drehung Atlas übernimmt,
/// wie viele Zeichen bzw. Zeilen eine Drehung bewegt (mit Bruchteilen feiner Räder) und wohin die Ansicht danach
/// kommt.</remarks>
unit Atlas.IDE.Editor.Wheel.Internals.Steps;

interface

uses
  Atlas.IDE.Editor.Wheel.Contract;

type
  TAtlasWheelSteps = record
  public const
    /// <summary>Delta einer Raste (WHEEL_DELTA).</summary>
    cNotch = 120;
    /// <summary>Zeichen je Raste ohne Windows-Einstellung.</summary>
    cDefaultChars = 3;
    /// <summary>Größere Werte je Raste gelten als „eine Seite“.</summary>
    cMaxPerNotch = 1000;
    /// <summary>Weiter rechts lässt Atlas die erste sichtbare Spalte nicht wandern.</summary>
    cMaxColumn = 4096;
  public
    /// <summary>Was Atlas mit der Drehung tut; Strg und Alt bleiben der IDE.</summary>
    class function Action(const AInput: TAtlasWheelInput): TAtlasWheelAction; static;
    /// <summary>Schritte aus ADelta bei APerNotch je Raste; ARest sammelt Bruchteile. Positiv = nach unten bzw.
    /// rechts.</summary>
    class function Steps(var ARest: Integer; ADelta, APerNotch: Integer): Integer; static;
    /// <summary>Erste sichtbare Spalte nach ASteps Zeichen, zwischen 1 und cMaxColumn.</summary>
    class function LeftColumn(ALeft, ASteps: Integer): Integer; static;
    /// <summary>Erste sichtbare Zeile nach ASteps Zeilen, zwischen 1 und ALineCount.</summary>
    class function TopRow(ATop, ASteps, ALineCount: Integer): Integer; static;
    /// <summary>Zeilen je Raste aus ASystemLines; „eine Seite“ und unsinnige Werte werden zu APageLines.</summary>
    class function LinesPerNotch(ASystemLines: Cardinal; APageLines: Integer): Integer; static;
    /// <summary>Zeichen je Raste aus ASystemChars; 0 und unsinnige Werte werden zu cDefaultChars.</summary>
    class function CharsPerNotch(ASystemChars: Cardinal): Integer; static;
  end;

implementation

uses
  System.Math;

{ TAtlasWheelSteps }

class function TAtlasWheelSteps.Action(const AInput: TAtlasWheelInput): TAtlasWheelAction;
begin
  Result := TAtlasWheelAction.None;
  if AInput.Ctrl or AInput.Alt then
  begin
    // Strg+Mausrad (Schriftgröße) und Alt+Mausrad bleiben der IDE.
    Exit;
  end;
  if AInput.LeftButton then
  begin
    if AInput.SelectEnabled and not AInput.Shift then
    begin
      Result := TAtlasWheelAction.ExtendSelection;
    end;
    Exit;
  end;
  if AInput.Shift and AInput.HorizontalEnabled then
  begin
    Result := TAtlasWheelAction.Horizontal;
  end;
end;

class function TAtlasWheelSteps.Steps(var ARest: Integer; ADelta, APerNotch: Integer): Integer;
var
  mTotal: Integer;
begin
  if (ADelta = 0) or (APerNotch <= 0) then
  begin
    Result := 0;
    Exit;
  end;
  // Nach oben gedreht (positives Delta) heißt nach oben bzw. links, also negative Schritte.
  if (ARest <> 0) and ((ARest > 0) <> (ADelta < 0)) then
  begin
    ARest := 0;
  end;
  mTotal := ARest - ADelta * APerNotch;
  Result := mTotal div cNotch;
  ARest := mTotal - Result * cNotch;
end;

class function TAtlasWheelSteps.LeftColumn(ALeft, ASteps: Integer): Integer;
begin
  Result := EnsureRange(ALeft + ASteps, 1, cMaxColumn);
end;

class function TAtlasWheelSteps.TopRow(ATop, ASteps, ALineCount: Integer): Integer;
begin
  Result := EnsureRange(ATop + ASteps, 1, Max(1, ALineCount));
end;

class function TAtlasWheelSteps.LinesPerNotch(ASystemLines: Cardinal; APageLines: Integer): Integer;
begin
  if (ASystemLines = 0) or (ASystemLines > cMaxPerNotch) then
  begin
    Result := Max(1, APageLines);
  end
  else
  begin
    Result := Integer(ASystemLines);
  end;
end;

class function TAtlasWheelSteps.CharsPerNotch(ASystemChars: Cardinal): Integer;
begin
  if (ASystemChars = 0) or (ASystemChars > cMaxPerNotch) then
  begin
    Result := cDefaultChars;
  end
  else
  begin
    Result := Integer(ASystemChars);
  end;
end;

end.
