/// <summary>Eine Versionsangabe für Server und Plugin.
/// Tools/Set-Version.ps1 schreibt nur hier, Tools/Check-Version.ps1 liest hier;
/// Atlas.Common.Product.Version und Atlas.Plugin.Product.Version verweisen auf
/// diese Konstante.</summary>
unit Atlas.Text.Product.Version;

interface

type
  /// <summary>Version von Atlas (SemVer).</summary>
  TAtlasVersion = record
  public const
    cVersion = '2.5.0-rc.2';
  end;

implementation

end.
