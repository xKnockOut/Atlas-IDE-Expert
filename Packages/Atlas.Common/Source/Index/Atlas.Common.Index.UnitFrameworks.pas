/// <summary>Framework eines Projekts (VCL oder FireMonkey) und Units, die nicht dazu passen (#3503), für die
/// Vervollständigung.</summary>
/// <remarks>
/// Framework eines Projekts (VCL oder FireMonkey) und Units, die dazu nicht passen (#3503): Die Vervollständigung
/// schlägt in einem VCL-Projekt keine FMX-Units und keine Units anderer Plattformen (iOS, Android, macOS, Linux)
/// vor, in einem FMX-Projekt keine VCL-Units. Erkannt wird das Framework an den uses-Listen: zuerst die der
/// Unit, dann die der Projekt-Units im Index. Verwendet ein Projekt beide Frameworks oder keins, gilt jede
/// Unit.</remarks>
unit Atlas.Common.Index.UnitFrameworks;

interface

uses
  Atlas.Common.Index.Contract;

{$SCOPEDENUMS ON}

type
  TUnitFramework = (Unknown, Vcl, Fmx);

  TUnitFrameworks = record
  public
    /// <summary>Framework nach den Unit-Namen AUsed; Unknown bei beiden oder keinem.</summary>
    class function OfUses(const AUsed: TArray<string>): TUnitFramework; static;
    /// <summary>Framework der Unit mit den uses AUsed, sonst das der Projekt-Units (nicht Bibliothek) in
    /// AIndex.</summary>
    class function OfProject(const AUsed: TArray<string>; const AIndex: ISymbolIndex): TUnitFramework; static;
    /// <summary>Passt die Unit AUnitName zum Framework AFramework? Bei Unknown immer.</summary>
    class function Fits(const AUnitName: string; AFramework: TUnitFramework): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils;

const
  /// <summary>Units der VCL ohne Namensraum (Unit-Bereichsnamen der VCL-Projekte).</summary>
  cVclPlainUnits: array[0..9] of string = ('Forms', 'Controls', 'StdCtrls', 'ExtCtrls', 'Graphics', 'Dialogs',
    'ComCtrls', 'Menus', 'Buttons', 'Grids');
  /// <summary>Namensräume der Programmierschnittstellen anderer Plattformen als Windows.</summary>
  cForeignApiPrefixes: array[0..5] of string = ('Androidapi.', 'iOSapi.', 'Macapi.', 'Posix.', 'Linuxapi.',
    'FMX.');
  /// <summary>Namensteile, die eine Unit einer anderen Plattform als Windows kennzeichnen (FMX.Grid.iOS,
  /// System.Android.Service).</summary>
  cForeignPlatformParts: array[0..6] of string = ('iOS', 'Android', 'Mac', 'MacOS', 'OSX', 'Linux', 'Posix');

function StartsWithAny(const AText: string; const APrefixes: array of string): Boolean;
var
  mPrefix: string;
begin
  for mPrefix in APrefixes do
  begin
    if StartsText(mPrefix, AText) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>Ein Namensteil von AUnitName hinter dem ersten ist ein Plattformname.</summary>
function HasForeignPlatformPart(const AUnitName: string): Boolean;
var
  mParts: TArray<string>;
  mIndex: Integer;
begin
  mParts := AUnitName.Split(['.']);
  for mIndex := 1 to High(mParts) do
  begin
    if MatchText(mParts[mIndex], cForeignPlatformParts) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

{ TUnitFrameworks }

class function TUnitFrameworks.OfUses(const AUsed: TArray<string>): TUnitFramework;
var
  mName: string;
  mVcl, mFmx: Boolean;
begin
  mVcl := False;
  mFmx := False;
  for mName in AUsed do
  begin
    mVcl := mVcl or StartsText('Vcl.', mName) or MatchText(mName, cVclPlainUnits);
    mFmx := mFmx or StartsText('FMX.', mName);
  end;
  Result := TUnitFramework.Unknown;
  if mVcl and not mFmx then
  begin
    Result := TUnitFramework.Vcl;
  end
  else if mFmx and not mVcl then
  begin
    Result := TUnitFramework.Fmx;
  end;
end;

class function TUnitFrameworks.OfProject(const AUsed: TArray<string>; const AIndex: ISymbolIndex): TUnitFramework;
var
  mUnit: TUnitIndex;
  mUnitFramework: TUnitFramework;
begin
  Result := OfUses(AUsed);
  if (Result <> TUnitFramework.Unknown) or (AIndex = nil) then
  begin
    Exit;
  end;
  for mUnit in AIndex.Units do
  begin
    if mUnit.Library_ then
    begin
      Continue;
    end;
    mUnitFramework := OfUses(mUnit.InterfaceUses + mUnit.ImplementationUses);
    if mUnitFramework = TUnitFramework.Unknown then
    begin
      Continue;
    end;
    // Projekt mit beiden Frameworks: keine Einschränkung.
    if (Result <> TUnitFramework.Unknown) and (Result <> mUnitFramework) then
    begin
      Exit(TUnitFramework.Unknown);
    end;
    Result := mUnitFramework;
  end;
end;

class function TUnitFrameworks.Fits(const AUnitName: string; AFramework: TUnitFramework): Boolean;
begin
  case AFramework of
    // Die VCL gibt es nur unter Windows: auch keine Units anderer Plattformen.
    TUnitFramework.Vcl:
      Result := not StartsWithAny(AUnitName, cForeignApiPrefixes) and not HasForeignPlatformPart(AUnitName);
    TUnitFramework.Fmx:
      Result := not StartsText('Vcl.', AUnitName);
  else
    Result := True;
  end;
end;

end.
