/// <summary>Lizenzregeln eines Projekts (#3615): stuft SPDX-Ausdrücke nach sbom.licenses.deny und sbom.licenses.review
/// ein.</summary>
/// <remarks>
/// Lizenzregeln eines Projekts (#3615): sbom.licenses.deny und sbom.licenses.review nennen Lizenzen als SPDX-Kennungen;
/// ein * am Ende heißt "beginnt mit" (GPL-*, LGPL-2.1*), Groß- und Kleinschreibung zählt nicht. Decide wertet den
/// Lizenzausdruck einer Bibliothek aus (TSpdxExpression.Rate): Bei OR darf man wählen, die Bibliothek ist so streng
/// wie ihre mildeste Alternative; bei AND gelten alle Teile; eine Ausnahme nach WITH hebt nichts auf. Das ist ein
/// Hinweis für die Prüfung, keine Rechtsberatung.</remarks>
unit Atlas.Common.Licenses.Policy;

interface

uses
  System.SysUtils,
  Atlas.Common.Licenses.Contract;

type
  TLicensePolicy = class
  public
    /// <summary>Trifft APattern auf die Kennung AId zu? Ein * am Ende steht für beliebige weitere Zeichen; AId mit
    /// + (GPL-2.0+) gilt auch als "-or-later" derselben Lizenz (GPL-2.0-or-later).</summary>
    class function Matches(const APattern, AId: string): Boolean; static;
    /// <summary>Ist APattern brauchbar: nicht leer, ohne Leerzeichen und Klammern, ein * nur am Ende?</summary>
    class function IsPattern(const APattern: string): Boolean; static;
    /// <summary>Trifft APattern auf mindestens eine Kennung der SPDX-Liste zu (oder ist es eine LicenseRef-Kennung)?
    /// Sonst ist es vermutlich ein Tippfehler.</summary>
    class function IsKnown(const APattern: string): Boolean; static;
    /// <summary>Stufe des kanonischen Lizenzausdrucks AExpression. Ein leerer Ausdruck ist Allowed (fehlende
    /// Lizenzen meldet sbom-component-incomplete).</summary>
    class function Decide(const AExpression: string; const ADeny, AReview: TArray<string>): TLicenseVerdict; static;
  end;

implementation

uses
  System.StrUtils,
  Atlas.Common.Licenses.Internals.SpdxIds,
  Atlas.Common.Licenses.SpdxExpression;

const
  cOrLater = '-or-later';

/// <summary>Das erste Muster aus APatterns, das auf AId zutrifft; '' ohne.</summary>
function FirstMatch(const APatterns: TArray<string>; const AId: string): string;
var
  mPattern: string;
begin
  Result := '';
  for mPattern in APatterns do
  begin
    if TLicensePolicy.Matches(mPattern, AId) then
    begin
      Exit(mPattern);
    end;
  end;
end;

function LevelOf(const AId: string; const ADeny, AReview: TArray<string>): TLicenseLevel;
begin
  Result := TLicenseLevel.Allowed;
  if FirstMatch(ADeny, AId) <> '' then
  begin
    Result := TLicenseLevel.Denied;
  end
  else if FirstMatch(AReview, AId) <> '' then
  begin
    Result := TLicenseLevel.Review;
  end;
end;

/// <summary>Trifft das kleingeschriebene Muster AMask auf die kleingeschriebene Kennung AId zu?</summary>
function MaskMatches(const AMask, AId: string): Boolean;
begin
  if (AMask <> '') and (AMask[Length(AMask)] = '*') then
  begin
    Result := StartsStr(Copy(AMask, 1, Length(AMask) - 1), AId);
  end
  else
  begin
    Result := AMask = AId;
  end;
end;

{ TLicensePolicy }

class function TLicensePolicy.Matches(const APattern, AId: string): Boolean;
var
  mMask, mId: string;
begin
  mMask := LowerCase(Trim(APattern));
  mId := LowerCase(Trim(AId));
  Result := (mMask <> '') and (mId <> '') and MaskMatches(mMask, mId);
  if not Result and (mMask <> '') and (mId <> '') and (mId[Length(mId)] = '+') then
  begin
    Result := MaskMatches(mMask, Copy(mId, 1, Length(mId) - 1) + cOrLater);
  end;
end;

class function TLicensePolicy.IsPattern(const APattern: string): Boolean;
var
  mText: string;
  mStar: Integer;
begin
  mText := Trim(APattern);
  mStar := Pos('*', mText);
  Result := (mText <> '') and (mText <> '*') and ((mStar = 0) or (mStar = Length(mText))) and
    (Pos(' ', mText) = 0) and (Pos('(', mText) = 0) and (Pos(')', mText) = 0);
end;

class function TLicensePolicy.IsKnown(const APattern: string): Boolean;
var
  mId, mPattern: string;
begin
  mPattern := Trim(APattern);
  // „Diese Fassung oder neuer“: Das „+“ gehört nicht zur Kennung.
  if EndsStr('+', mPattern) then
  begin
    mPattern := TrimRight(Copy(mPattern, 1, Length(mPattern) - 1));
  end;
  Result := StartsText('LicenseRef-', mPattern) or StartsText('DocumentRef-', mPattern);
  for mId in cSpdxLicenseIds do
  begin
    if Result then
    begin
      Break;
    end;
    Result := Matches(mPattern, mId);
  end;
end;

class function TLicensePolicy.Decide(const AExpression: string; const ADeny, AReview: TArray<string>):
  TLicenseVerdict;
var
  mRating: TSpdxRating;
begin
  mRating := TSpdxExpression.Rate(AExpression,
    function(const AId: string): Integer
    begin
      Result := Ord(LevelOf(AId, ADeny, AReview));
    end);
  Result := Default(TLicenseVerdict);
  Result.Level := TLicenseLevel(mRating.Level);
  Result.Id := mRating.Id;
  if Result.Level = TLicenseLevel.Denied then
  begin
    Result.Pattern := FirstMatch(ADeny, mRating.Id);
  end
  else if Result.Level = TLicenseLevel.Review then
  begin
    Result.Pattern := FirstMatch(AReview, mRating.Id);
  end;
end;

end.
