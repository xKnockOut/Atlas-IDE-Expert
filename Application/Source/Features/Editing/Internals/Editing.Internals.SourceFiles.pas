/// <summary>Dateien dateiübergreifender Umbauten: Text, Syntaxbaum und die Stellen der Verwendungen je Datei.</summary>
/// <remarks>
/// Dateien dateiübergreifender Umbauten (Methode ohne Self, Typalias): Text, Syntaxbaum und die Stellen der
/// Verwendungen je Datei.</remarks>
unit Editing.Internals.SourceFiles;

interface

uses
  Atlas.Common.Pascal.SyntaxTree;

type
  /// <summary>Datei eines dateiübergreifenden Umbaus: Text, Baum und Anfang des Namens je Verwendung
  /// (0-basierte Offsets; ohne Deklaration und Kopf).</summary>
  TEditingSourceFile = record
    FileName: string;
    Text: string;
    Tree: TSyntaxTree;
    Offsets: TArray<Integer>;
    /// <summary>Datei AFileName mit Text und Syntaxbaum ATree, noch ohne Stellen.</summary>
    class function Create(const AFileName, AText: string; ATree: TSyntaxTree): TEditingSourceFile; overload;
      static;
    /// <summary>Datei AFileName mit Text, Syntaxbaum ATree und den Offsets AOffsets der Verwendungen.</summary>
    class function Create(const AFileName, AText: string; ATree: TSyntaxTree;
      const AOffsets: TArray<Integer>): TEditingSourceFile; overload; static;
  end;

implementation

{ TEditingSourceFile }

class function TEditingSourceFile.Create(const AFileName, AText: string; ATree: TSyntaxTree): TEditingSourceFile;
begin
  Result := Create(AFileName, AText, ATree, nil);
end;

class function TEditingSourceFile.Create(const AFileName, AText: string; ATree: TSyntaxTree;
  const AOffsets: TArray<Integer>): TEditingSourceFile;
begin
  Result.FileName := AFileName;
  Result.Text := AText;
  Result.Tree := ATree;
  Result.Offsets := AOffsets;
end;

end.
