/// <summary>Dateimasken wie „*.dll“ ohne Groß-/Kleinschreibung, auf jedem Betriebssystem gleich (#3613).</summary>
/// <remarks>
/// Dateimasken für das Auflisten von Ordnern (#3613): "*.dll", "LICENSE*", "?.txt". Ohne Beachtung der
/// Groß- und Kleinschreibung, auf jedem Betriebssystem gleich (die Masken der Betriebssysteme unterscheiden
/// sich).</remarks>
unit Atlas.Common.RuntimeFiles.Masks;

interface

type
  TRuntimeFileMasks = class
  public
    /// <summary>True, wenn der Dateiname AName die Maske AMask erfüllt; * steht für beliebig viele Zeichen, ? für
    /// genau eins. Eine leere Maske passt auf nichts.</summary>
    class function Matches(const AName, AMask: string): Boolean; static;
  end;

implementation

uses
  System.SysUtils;

{ TRuntimeFileMasks }

class function TRuntimeFileMasks.Matches(const AName, AMask: string): Boolean;
var
  mName, mMask, mStarName, mStarMask: Integer;
begin
  Result := False;
  if AMask = '' then
  begin
    Exit;
  end;
  mName := 1;
  mMask := 1;
  mStarMask := 0;
  mStarName := 0;
  while mName <= Length(AName) do
  begin
    if (mMask <= Length(AMask)) and (AMask[mMask] = '*') then
    begin
      // Den Stern merken: Er darf später mehr Zeichen aufnehmen.
      mStarMask := mMask;
      mStarName := mName;
      Inc(mMask);
    end
    else if (mMask <= Length(AMask)) and ((AMask[mMask] = '?') or SameText(AName[mName], AMask[mMask])) then
    begin
      Inc(mName);
      Inc(mMask);
    end
    else if mStarMask > 0 then
    begin
      Inc(mStarName);
      mName := mStarName;
      mMask := mStarMask + 1;
    end
    else
    begin
      Exit;
    end;
  end;
  while (mMask <= Length(AMask)) and (AMask[mMask] = '*') do
  begin
    Inc(mMask);
  end;
  Result := mMask > Length(AMask);
end;

end.
