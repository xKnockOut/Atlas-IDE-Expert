/// <summary>Wählbare Vergleichsbasis der Versionsverwaltung: letzter Stand, Upstream, Branch, Abzweigpunkt oder
/// Revision, für Git und SVN gleich.</summary>
/// <remarks>
/// Vergleichsbasis (#898, #2583), ohne VCL und Open Tools API. TAtlasVcsBase sagt, womit verglichen wird,
/// IAtlasVcsComparison löst das je System auf (ein Aufruf je Wahl) und liefert danach den Inhalt einer Datei in
/// diesem Stand:
///   Basis        Git                                    SVN
///   WorkingCopy  HEAD                                   BASE
///   Upstream     @{upstream}                            HEAD
///   Branch       refs/heads, refs/remotes, origin       ^/&lt;projekt&gt;/branches/&lt;Name&gt; bzw. trunk @HEAD
///   BranchPoint  merge-base HEAD &lt;Hauptbranch&gt;          Revision der Kopie (log --stop-on-copy)
///   Revision     rev-parse                              Revisionsnummer
/// </remarks>
unit Atlas.VersionControl.Repository.Contract.Comparison;

interface

uses
  System.SysUtils,
  Atlas.VersionControl.Repository.Contract;

type
{$SCOPEDENUMS ON}
  /// <summary>Womit verglichen wird. WorkingCopy: letzter Stand der Arbeitskopie (Git HEAD, SVN BASE). Upstream:
  /// neuester Stand im Repository. Branch: Spitze eines anderen Branchs. BranchPoint: Stand, an dem der aktuelle
  /// Branch vom Hauptbranch abzweigt. Revision: ein bestimmter Commit.</summary>
  TAtlasVcsBaseKind = (WorkingCopy, Upstream, Branch, BranchPoint, Revision);
{$SCOPEDENUMS OFF}

  /// <summary>Gewählte Vergleichsbasis; als Text in den Einstellungen (editor.gitGutter.base).</summary>
  TAtlasVcsBase = record
    Kind: TAtlasVcsBaseKind;
    /// <summary>Branch: Name wie in TAtlasVcsRef.Name, SVN auch "trunk". Revision: Git-Hash oder Ref, SVN "42" bzw.
    /// "r42". Sonst ''.</summary>
    Name: string;
    /// <summary>Basis AKind mit AName; ohne Namen, wo einer nötig ist, der letzte Stand der Arbeitskopie.</summary>
    class function Make(AKind: TAtlasVcsBaseKind; const AName: string): TAtlasVcsBase; static;
    /// <summary>Basis aus dem Text der Einstellung: workingCopy, upstream, branch:&lt;Name&gt;, branchPoint oder
    /// revision:&lt;Kennung&gt;; Unbekanntes und Leeres ist workingCopy.</summary>
    class function FromText(const AText: string): TAtlasVcsBase; static;
    /// <summary>Text der Einstellung, den FromText wieder liest.</summary>
    function ToText: string;
  end;

  /// <summary>Aufgelöste Basis: der Stand, aus dem ContentAt liest.</summary>
  TAtlasVcsBaseStand = record
    /// <summary>Git: Hash, SVN: Revision oder "HEAD"; '' = letzter Stand der Arbeitskopie.</summary>
    Revision: string;
    /// <summary>SVN, Branch: Ordner im Repository ohne "^/" ("Kasse/trunk"), aus dem statt aus dem eigenen Pfad
    /// gelesen wird; sonst ''.</summary>
    Path: string;
    /// <summary>Git, Revision: Den ersten Vorgänger (^1) gibt es, er fehlt nur im flachen Klon; das Ergebnis ist dann
    /// Failed.</summary>
    Shallow: Boolean;
    /// <summary>Stand ARevision im Ordner APath.</summary>
    class function Make(const ARevision, APath: string): TAtlasVcsBaseStand; static;
  end;

  /// <summary>Vergleich mit einer wählbaren Basis (#898, #2583). Git, SVN und die leere Umsetzung bieten diese
  /// Schnittstelle zusätzlich zu IAtlasVersionControl (Supports). Git liest nur das lokale Repository; SVN spricht
  /// außer bei WorkingCopy mit dem Server. Jede Methode der Git- und SVN-Umsetzung startet Prozesse: nur aus einem
  /// Hintergrund-Thread aufrufen, mit Zeitlimit. Die leere Umsetzung liefert ihr Outcome.</summary>
  IAtlasVcsComparison = interface
    ['{B0D6B8F4-6E5C-4C57-9B4A-3F0E6A1D2C78}']
    /// <summary>Stand zu ABase; Failed, wenn es ihn nicht gibt (Branch gelöscht, kein Upstream). AMainBranch ist der
    /// Hauptbranch für den Abzweigpunkt unter Git ('' = main, sonst master); SVN kennt ihn aus der Kopie. Auf dem
    /// Hauptbranch von SVN gibt es keinen Abzweigpunkt: dort gilt der letzte Stand der Arbeitskopie.</summary>
    function ResolveBase(const ABase: TAtlasVcsBase; const AMainBranch: string;
      out AStand: TAtlasVcsBaseStand): TAtlasVcsOutcome;
    /// <summary>Inhalt von AFileName (vollständiger Pfad) im Stand AStand. Ok: AFound sagt, ob es die Datei dort
    /// gibt (sonst ist AContent leer). Jedes andere Ergebnis: Über den Stand ist nichts bekannt (Server antwortet
    /// nicht, Anmeldung nötig, Zeitlimit).</summary>
    function ContentAt(const AFileName: string; const AStand: TAtlasVcsBaseStand; out AContent: TBytes;
      out AFound: Boolean): TAtlasVcsOutcome;
  end;

implementation

const
  /// <summary>Schlüsselwörter der Einstellung je Art.</summary>
  cKeywords: array[TAtlasVcsBaseKind] of string = ('workingCopy', 'upstream', 'branch', 'branchPoint', 'revision');
  /// <summary>Arten, die einen Namen brauchen (Schlüsselwort:Name).</summary>
  cNamed = [TAtlasVcsBaseKind.Branch, TAtlasVcsBaseKind.Revision];
  /// <summary>Trenner zwischen Schlüsselwort und Name.</summary>
  cNameSeparator = ':';

{ TAtlasVcsBase }

class function TAtlasVcsBase.Make(AKind: TAtlasVcsBaseKind; const AName: string): TAtlasVcsBase;
begin
  Result.Kind := AKind;
  Result.Name := '';
  if AKind in cNamed then
  begin
    Result.Name := Trim(AName);
    if Result.Name = '' then
    begin
      Result.Kind := TAtlasVcsBaseKind.WorkingCopy;
    end;
  end;
end;

class function TAtlasVcsBase.FromText(const AText: string): TAtlasVcsBase;
var
  mKind: TAtlasVcsBaseKind;
  mKeyword, mName: string;
  mSeparator: Integer;
begin
  mKeyword := Trim(AText);
  mName := '';
  mSeparator := Pos(cNameSeparator, mKeyword);
  if mSeparator > 0 then
  begin
    mName := Copy(mKeyword, mSeparator + 1, MaxInt);
    mKeyword := Trim(Copy(mKeyword, 1, mSeparator - 1));
  end;
  Result := Make(TAtlasVcsBaseKind.WorkingCopy, '');
  for mKind := Low(TAtlasVcsBaseKind) to High(TAtlasVcsBaseKind) do
  begin
    if SameText(cKeywords[mKind], mKeyword) then
    begin
      Result := Make(mKind, mName);
    end;
  end;
end;

function TAtlasVcsBase.ToText: string;
begin
  Result := cKeywords[Kind];
  if Kind in cNamed then
  begin
    Result := Result + cNameSeparator + Name;
  end;
end;

{ TAtlasVcsBaseStand }

class function TAtlasVcsBaseStand.Make(const ARevision, APath: string): TAtlasVcsBaseStand;
begin
  Result.Revision := ARevision;
  Result.Path := APath;
  Result.Shallow := False;
end;

end.
