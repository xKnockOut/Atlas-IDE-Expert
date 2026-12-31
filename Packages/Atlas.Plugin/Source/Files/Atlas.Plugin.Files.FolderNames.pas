/// <summary>Ordnername zu einem Quellordner: lesbar und je Quelle eindeutig.</summary>
/// <remarks>
/// Atlas legt Daten zu einem Projektordner in einem eigenen Ordner ab (Kopie des Bau-Zwillings #2303, lokaler Verlauf
/// #4005). Der Name besteht aus dem Anfang des Ordnernamens und einer Prüfsumme des ganzen Pfads; Groß- und
/// Kleinschreibung und ein Trenner am Ende zählen nicht.
/// </remarks>
unit Atlas.Plugin.Files.FolderNames;

interface

type
  TAtlasFolderNames = class
  public
    /// <summary>Ordner zu ARoot unter ABase: Name der Wurzel und eine Prüfsumme ihres Pfads.</summary>
    class function Below(const ABase, ARoot: string): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.Hash;

const
  /// <summary>So viel vom Namen der Wurzel steht im Namen des Ordners.</summary>
  cMaxNameLength = 30;

{ TAtlasFolderNames }

class function TAtlasFolderNames.Below(const ABase, ARoot: string): string;
var
  mRoot: string;
begin
  mRoot := ExcludeTrailingPathDelimiter(ARoot);
  Result := IncludeTrailingPathDelimiter(ABase) + Copy(ExtractFileName(mRoot), 1, cMaxNameLength) + '-' +
    THashFNV1a32.GetHashString(LowerCase(mRoot));
end;

end.
