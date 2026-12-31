/// <summary>Vergleichsbasis der Änderungsmarken (editor.gitGutter.base): Text der Einstellung und Eintrag der
/// Auswahl.</summary>
/// <remarks>
/// Vergleichsbasis der Änderungsmarken (#898) als Text der Einstellung editor.gitGutter.base, ohne VCL und OTA:
/// workingCopy (letzter Stand der Arbeitskopie), upstream (neuester Stand im Repository), branchPoint (Abzweigpunkt vom
/// Hauptbranch) oder branch:&lt;Name&gt;. Die Einstellungsseite bietet die drei festen Werte an; ein Branch, der in der
/// Datei steht, ist ein weiterer Eintrag dahinter und bleibt beim Speichern erhalten. Die Bedeutung der Werte kennt
/// TAtlasVcsBase (Atlas.VersionControl.Repository.Contract.Comparison).</remarks>
unit Atlas.IDE.Base.Settings.Hosting.CompareBases;

interface

type
  /// <summary>Vergleichsbasen der Einstellung editor.gitGutter.base als Auswahl.</summary>
  TAtlasCompareBases = class
  public const
    cWorkingCopy = 'workingCopy';
    cUpstream = 'upstream';
    cBranchPoint = 'branchPoint';
  public
    /// <summary>Feste Werte in der Reihenfolge der Auswahl.</summary>
    class function Fixed: TArray<string>; static;
    /// <summary>Eintrag zu ABase: Index in Fixed (ohne Groß-/Kleinschreibung), leer der erste, alles andere der
    /// Eintrag dahinter.</summary>
    class function ChoiceOf(const ABase: string): Integer; static;
    /// <summary>Text zum Eintrag AChoice; außerhalb der festen Werte ALoaded unverändert.</summary>
    class function BaseOf(AChoice: Integer; const ALoaded: string): string; static;
  end;

implementation

uses
  System.SysUtils;

{ TAtlasCompareBases }

class function TAtlasCompareBases.Fixed: TArray<string>;
begin
  Result := TArray<string>.Create(cWorkingCopy, cUpstream, cBranchPoint);
end;

class function TAtlasCompareBases.ChoiceOf(const ABase: string): Integer;
var
  mFixed: TArray<string>;
  mIndex: Integer;
begin
  mFixed := Fixed;
  Result := Length(mFixed);
  if ABase.Trim = '' then
  begin
    Exit(0);
  end;
  for mIndex := 0 to High(mFixed) do
  begin
    if SameText(mFixed[mIndex], ABase.Trim) then
    begin
      Result := mIndex;
    end;
  end;
end;

class function TAtlasCompareBases.BaseOf(AChoice: Integer; const ALoaded: string): string;
var
  mFixed: TArray<string>;
begin
  mFixed := Fixed;
  Result := ALoaded;
  if (AChoice >= 0) and (AChoice <= High(mFixed)) then
  begin
    Result := mFixed[AChoice];
  end;
end;

end.
