/// <summary>Überschriebene Routine eines Vorfahren, für Code Lens und die Marken am Rand.</summary>
unit Lsp.Internals.OverriddenRoutine;

interface

uses
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Semantics.NameResolver;

const
  /// <summary>Symbole, die eine Routine eines Vorfahren überschreiben können.</summary>
  cOverridableKinds = [TIndexSymbolKind.Method, TIndexSymbolKind.Constructor_, TIndexSymbolKind.Routine];

type
  TCodeLensLocation = record
    FileName: string;
    Range: TTextRange;
    /// <summary>Stelle ARange in AFileName.</summary>
    class function At(const AFileName: string; const ARange: TTextRange): TCodeLensLocation; static;
  end;

  /// <summary>Vorfahr, dessen Routine eine Methode überschreibt.</summary>
  TCodeLensOverride = record
    /// <summary>Name des Vorfahren.</summary>
    Owner: string;
    /// <summary>Deklaration der Routine im Vorfahren.</summary>
    Target: TCodeLensLocation;
  end;

  /// <summary>Sucht die Routine, die eine Methode überschreibt.</summary>
  TOverriddenRoutine = class
  public
    /// <summary>Nächster Vorfahr von AType, der die Routine AName deklariert (auch für die Zeilenleiste #768);
    /// AFound nennt ihn und die Deklaration. False, wenn keiner im Index steht.</summary>
    class function Find(AResolver: TNameResolver; const AIndex: ISymbolIndex;
      const ACurrent: TUnitIndex; const AType: TIndexSymbol; const AName: string;
      out AFound: TCodeLensOverride): Boolean; static;
    /// <summary>Unit der Datei AFileName: ACurrent (Stand aus dem Editor), wenn sie es ist, sonst aus AIndex.
    /// </summary>
    class function UnitOfFile(const AIndex: ISymbolIndex; const ACurrent: TUnitIndex; const AFileName: string;
      out AUnit: TUnitIndex): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.PathKeys;

const
  /// <summary>So viele Vorfahren höchstens; Schutz vor Kreisen.</summary>
  cMaxDepth = 32;

{ TCodeLensLocation }

class function TCodeLensLocation.At(const AFileName: string; const ARange: TTextRange): TCodeLensLocation;
begin
  Result.FileName := AFileName;
  Result.Range := ARange;
end;

{ TOverriddenRoutine }

class function TOverriddenRoutine.UnitOfFile(const AIndex: ISymbolIndex; const ACurrent: TUnitIndex; const AFileName: string;
  out AUnit: TUnitIndex): Boolean;
begin
  if TPathKeys.Same(AFileName, ACurrent.FileName) then
  begin
    AUnit := ACurrent;
    Exit(True);
  end;
  Result := AIndex.FindFile(AFileName, AUnit);
end;

class function TOverriddenRoutine.Find(AResolver: TNameResolver; const AIndex: ISymbolIndex;
  const ACurrent: TUnitIndex; const AType: TIndexSymbol; const AName: string; out AFound: TCodeLensOverride): Boolean;
var
  mAncestors: TArray<string>;
  mFromUnit, mOwnerUnit: TUnitIndex;
  mAncestor: TResolvedSymbol;
  mSymbol: TIndexSymbol;
  mDepth: Integer;
  mName: string;
begin
  Result := False;
  mFromUnit := ACurrent;
  mAncestors := AType.Ancestors;
  for mDepth := 1 to cMaxDepth do
  begin
    if Length(mAncestors) = 0 then
    begin
      Exit;
    end;
    mName := mAncestors[0];
    if (Pos('<', mName) > 0) or not AResolver.ResolveTypeFrom(mFromUnit, mName, mAncestor) or
      not UnitOfFile(AIndex, ACurrent, mAncestor.FileName, mOwnerUnit) then
    begin
      Exit;
    end;
    for mSymbol in mOwnerUnit.Symbols do
    begin
      if (mSymbol.Kind in cOverridableKinds) and SameText(mSymbol.Container, mAncestor.QualifiedName) and
        SameText(mSymbol.Name, AName) then
      begin
        AFound.Owner := mAncestor.Name;
        AFound.Target := TCodeLensLocation.At(mOwnerUnit.FileName, mSymbol.SelectionRange);
        Exit(True);
      end;
    end;
    mFromUnit := mOwnerUnit;
    mAncestors := mAncestor.Ancestors;
  end;
end;

end.
