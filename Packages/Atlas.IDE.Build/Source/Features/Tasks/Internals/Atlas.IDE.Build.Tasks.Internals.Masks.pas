/// <summary>Masken der Projektaufgaben ohne VCL und Open Tools API: Welche gespeicherte Datei gehört zu einer Aufgabe
/// mit runOn „save“?</summary>
/// <remarks>
/// Masken der Projektaufgaben (#2299), Teil ohne VCL und Open Tools API: Welche gespeicherte Datei gehört zu einer
/// Aufgabe mit runOn "save"?
/// - files: Masken relativ zum Ordner der atlas.json, aus der die Aufgabe stammt (bei einer globalen Aufgabe der
///   Projektordner): "**" über Ordner, "*" und "?" innerhalb eines Ordners, "/" und "\" gleich, ohne Groß-/
///   Kleinschreibung (Atlas.Text.Glob). Ein Ordnername ohne Platzhalter nimmt alles darunter mit.
/// - Ein vorangestelltes ! schließt aus; ausgeschlossen gilt vor allem, was passt. Stehen nur Ausschlüsse da (oder
///   keine Maske), gelten für das Einschließen die Vorgaben: Pascal-Quelltext, also *.pas, *.dpr, *.dpk, *.inc.
/// - Eine Datei außerhalb des Ordners passt nie.</remarks>
unit Atlas.IDE.Build.Tasks.Internals.Masks;

interface

type
  TAtlasTaskMasks = class
  public const
    cExcludePrefix = '!';
  public
    /// <summary>Die Masken, wenn files fehlt: "**/*.pas", "**/*.dpr", "**/*.dpk", "**/*.inc".</summary>
    class function Defaults: TArray<string>; static;
    /// <summary>Pfad von AFileName unter ADir mit "/" ohne Anfang; False, wenn die Datei nicht unter ADir liegt
    /// oder ADir leer ist.</summary>
    class function RelativeTo(const ADir, AFileName: string; out ARelative: string): Boolean; static;
    /// <summary>Passt AFileName (voller Pfad) auf AMasks, bezogen auf ADir?</summary>
    class function Matches(const AMasks: TArray<string>; const ADir, AFileName: string): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.Glob;

{ TAtlasTaskMasks }

class function TAtlasTaskMasks.Defaults: TArray<string>;
begin
  Result := TArray<string>.Create('**/*.pas', '**/*.dpr', '**/*.dpk', '**/*.inc');
end;

class function TAtlasTaskMasks.RelativeTo(const ADir, AFileName: string; out ARelative: string): Boolean;
var
  mDir: string;
begin
  ARelative := '';
  mDir := TTextGlob.Normalize(ADir);
  while (mDir <> '') and (mDir[Length(mDir)] = '/') do
  begin
    Delete(mDir, Length(mDir), 1);
  end;
  Result := mDir <> '';
  if not Result then
  begin
    Exit;
  end;
  ARelative := TTextGlob.Normalize(AFileName);
  Result := (Length(ARelative) > Length(mDir) + 1) and (Copy(ARelative, 1, Length(mDir) + 1) = mDir + '/');
  if Result then
  begin
    ARelative := Copy(ARelative, Length(mDir) + 2, MaxInt);
  end
  else
  begin
    ARelative := '';
  end;
end;

/// <summary>Ob eine der Masken in AMasks (ohne das Zeichen vor dem Text) auf ARelative passt.</summary>
function AnyMatches(const AMasks: TArray<string>; const ARelative: string): Boolean;
var
  mMask: string;
begin
  for mMask in AMasks do
  begin
    if TTextGlob.Matches(mMask, ARelative) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>Einschließende und ausschließende Masken getrennt; Leere fallen weg.</summary>
procedure SplitMasks(const AMasks: TArray<string>; out AInclude, AExclude: TArray<string>);
var
  mMask, mText: string;
begin
  AInclude := nil;
  AExclude := nil;
  for mMask in AMasks do
  begin
    mText := Trim(mMask);
    if (mText <> '') and (mText[1] = TAtlasTaskMasks.cExcludePrefix) then
    begin
      mText := Trim(Copy(mText, 2, MaxInt));
      if mText <> '' then
      begin
        AExclude := AExclude + [mText];
      end;
    end
    else if mText <> '' then
    begin
      AInclude := AInclude + [mText];
    end;
  end;
end;

class function TAtlasTaskMasks.Matches(const AMasks: TArray<string>; const ADir, AFileName: string): Boolean;
var
  mRelative: string;
  mInclude, mExclude: TArray<string>;
begin
  Result := RelativeTo(ADir, AFileName, mRelative);
  if not Result then
  begin
    Exit;
  end;
  SplitMasks(AMasks, mInclude, mExclude);
  if Length(mInclude) = 0 then
  begin
    mInclude := Defaults;
  end;
  Result := AnyMatches(mInclude, mRelative) and not AnyMatches(mExclude, mRelative);
end;

end.
