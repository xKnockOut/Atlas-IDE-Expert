/// <summary>Entscheidungen der Anmeldung des Moduls Lesezeichen, ohne VCL und OTA.</summary>
/// <remarks>
/// Entscheidungen, die Atlas.IDE.Bookmarks.Shell.Composition und Atlas.IDE.Bookmarks.Shell.Commands beim Anmelden
/// brauchen (#622, #1104): Tasten der Befehle je nach Einstellung, Kennungen der Zifferntasten und ob die Spalte der
/// schnellen Lesezeichen in einer Startstufe läuft.</remarks>
unit Atlas.IDE.Bookmarks.Core.CommandPlan;

interface

uses
  Atlas.IDE.Base.Foundation.Modules;

type
  /// <summary>Tasten, Kennungen und Startstufen der Befehle.</summary>
  TAtlasBookmarksCommandPlan = record
  public const
    /// <summary>Kennung „Springen zu Nummer n“ ohne die Nummer.</summary>
    cJumpIdPrefix = 'Atlas.QuickBookmarkJump';
    /// <summary>Kennung „Nummer n setzen“ ohne die Nummer.</summary>
    cSetIdPrefix = 'Atlas.QuickBookmarkSet';
  public
    /// <summary>Taste AKey, wenn AOn; sonst 0 (kein Kürzel).</summary>
    class function KeyWhen(AOn: Boolean; AKey: Integer): Integer; static;
    /// <summary>Taste für „Schnelles Lesezeichen“: nur mit schnellen Lesezeichen und Wartezeit für die zweite
    /// Taste.</summary>
    class function ChordKey(AQuick: Boolean; AChordWait, AKey: Integer): Integer; static;
    /// <summary>Kennung der Zifferntaste ANumber: springen bzw. Nummer setzen.</summary>
    class function NumberCommandId(ANumber: Integer; AJump: Boolean): string; static;
    /// <summary>Läuft die Spalte in der Startstufe ALevel? Im normalen Start immer, im abgesicherten nur mit
    /// schnellen Lesezeichen, im minimalen nie.</summary>
    class function QuickColumnRuns(ALevel: TAtlasSafeLevel; AQuick: Boolean): Boolean; static;
  end;

implementation

uses
  System.SysUtils;

{ TAtlasBookmarksCommandPlan }

class function TAtlasBookmarksCommandPlan.KeyWhen(AOn: Boolean; AKey: Integer): Integer;
begin
  Result := 0;
  if AOn then
  begin
    Result := AKey;
  end;
end;

class function TAtlasBookmarksCommandPlan.ChordKey(AQuick: Boolean; AChordWait, AKey: Integer): Integer;
begin
  Result := KeyWhen(AQuick and (AChordWait > 0), AKey);
end;

class function TAtlasBookmarksCommandPlan.NumberCommandId(ANumber: Integer; AJump: Boolean): string;
begin
  if AJump then
  begin
    Result := cJumpIdPrefix + IntToStr(ANumber);
  end
  else
  begin
    Result := cSetIdPrefix + IntToStr(ANumber);
  end;
end;

class function TAtlasBookmarksCommandPlan.QuickColumnRuns(ALevel: TAtlasSafeLevel; AQuick: Boolean): Boolean;
begin
  Result := (ALevel <> TAtlasSafeLevel.Minimal) and ((ALevel = TAtlasSafeLevel.Normal) or AQuick);
end;

end.
