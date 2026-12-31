/// <summary>Gemeinsame Grundlage der LSP-Dienste über Dokumentspeicher, Symbolindex und Projektdateien.</summary>
/// <remarks>
/// Gemeinsame Grundlage der LSP-Dienste, die über Dokumentspeicher und
/// Symbolindex arbeiten (Definition, Hervorhebung, semantische Token …), und
/// derer, die zusätzlich Projektdateien lesen (Referenzen, Hierarchien,
/// Datenfluss, Auswirkungen, Code Lens). Die Dienste übernehmen nur die
/// Felder; was sie damit tun, bleibt bei ihnen.</remarks>
unit Atlas.Common.Semantics.Feature;

interface

uses
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Contract;

type
  /// <summary>Projektdateien, die nach Verweisen durchsucht werden.</summary>
  TProjectFilesProvider = reference to function: TArray<string>;

  /// <summary>Dienst mit Dokumentspeicher, Symbolindex und optionalem Nachladen von Units (AEnsureUnit = nil:
  /// nur der Index).</summary>
  TIndexFeature = class(TInterfacedObject)
  protected
    FStore: IDocumentStore;
    FIndex: ISymbolIndex;
    FEnsureUnit: TEnsureUnitFunc;
  public
    /// <summary>Dienst über den Dokumentspeicher AStore und den Index AIndex; AEnsureUnit lädt fehlende Units
    /// nach.</summary>
    constructor Create(const AStore: IDocumentStore; const AIndex: ISymbolIndex; const AEnsureUnit: TEnsureUnitFunc);
  end;

  /// <summary>Wie TIndexFeature, dazu Lesen nicht geöffneter Dateien und die Projektdateien.</summary>
  TProjectFeature = class(TIndexFeature)
  protected
    FReadText: TDocumentReadText;
    FFiles: TProjectFilesProvider;
  public
    /// <summary>Wie TIndexFeature, dazu AReadText für Dateien des Projekts und AFiles für deren Liste.</summary>
    constructor Create(const AStore: IDocumentStore; const AIndex: ISymbolIndex; const AReadText: TDocumentReadText;
      const AFiles: TProjectFilesProvider; const AEnsureUnit: TEnsureUnitFunc);
  end;

/// <summary>Unit der Datei AFileName: ACurrent (Stand aus dem Editor), wenn sie es ist, sonst aus AIndex.</summary>
function UnitOfFile(const AIndex: ISymbolIndex; const ACurrent: TUnitIndex; const AFileName: string;
  out AUnit: TUnitIndex): Boolean;

implementation

uses
  System.SysUtils,
  Atlas.Text.PathKeys;

function UnitOfFile(const AIndex: ISymbolIndex; const ACurrent: TUnitIndex; const AFileName: string;
  out AUnit: TUnitIndex): Boolean;
begin
  if TPathKeys.Same(AFileName, ACurrent.FileName) then
  begin
    AUnit := ACurrent;
    Exit(True);
  end;
  Result := AIndex.FindFile(AFileName, AUnit);
end;

{ TIndexFeature }

constructor TIndexFeature.Create(const AStore: IDocumentStore; const AIndex: ISymbolIndex;
  const AEnsureUnit: TEnsureUnitFunc);
begin
  inherited Create;
  FStore := AStore;
  FIndex := AIndex;
  FEnsureUnit := AEnsureUnit;
end;

{ TProjectFeature }

constructor TProjectFeature.Create(const AStore: IDocumentStore; const AIndex: ISymbolIndex;
  const AReadText: TDocumentReadText; const AFiles: TProjectFilesProvider; const AEnsureUnit: TEnsureUnitFunc);
begin
  inherited Create(AStore, AIndex, AEnsureUnit);
  FReadText := AReadText;
  FFiles := AFiles;
end;

end.
