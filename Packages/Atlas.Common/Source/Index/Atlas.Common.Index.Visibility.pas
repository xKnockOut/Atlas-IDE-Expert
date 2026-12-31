/// <summary>Sichtbarkeit eines Symbols als Schlüsselwort im Quelltext.</summary>
unit Atlas.Common.Index.Visibility;

interface

uses
  Atlas.Common.Index.Contract;

/// <summary>Schlüsselwort der Sichtbarkeit: "public", "published", "strict protected" …</summary>
function VisibilityKeyword(AVisibility: TIndexVisibility): string;

implementation

function VisibilityKeyword(AVisibility: TIndexVisibility): string;
begin
  case AVisibility of
    TIndexVisibility.Published:
      Result := 'published';
    TIndexVisibility.Protected:
      Result := 'protected';
    TIndexVisibility.StrictProtected:
      Result := 'strict protected';
    TIndexVisibility.Private:
      Result := 'private';
    TIndexVisibility.StrictPrivate:
      Result := 'strict private';
  else
    Result := 'public';
  end;
end;

end.
