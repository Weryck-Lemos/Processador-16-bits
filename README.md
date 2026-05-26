# Processador RISC de 16 bits — Sistemas Digitais

Este repositório contém a especificação formal e a descrição de hardware em Verilog de um processador RISC customizado de 16 bits. O projeto foi desenvolvido como requisito prático para a disciplina de **Sistemas Digitais** da **Universidade Federal do Ceará (UFC) — Campus Quixadá**.

## 👥 Autores
* **Weryck Lemos**
* **Jones Batista**

---

## 🛠️ Especificações de Arquitetura e Hierarquia

O ecossistema do processador adota uma abordagem estritamente modular dividida de forma *top-down*. O acoplamento estrutural é definido a partir do módulo topo (`top_module.v`), que interconecta as seguintes unidades:

### Unidade de Controle (`control_unit.v`)
Responsável pelo sequenciamento lógico de toda a CPU, encapsulando os seguintes blocos:
* **Contador de Programa (`PC`):** Mantém o ponteiro de execução linear de instruções.
* **Registrador de Instrução (`IR`):** Armazena temporariamente a palavra de 16 bits vinda da memória de programa para decodificação.
* **Máquina de Estados Finitos (`FSM.v`):** MEF síncrona que gerencia o ciclo completo de instrução (*Fetch*, *Decode*, *Execute*) e distribui os sinais de controle de escrita (`Rd_wr`, `RAM_we`) e seleção de barramento (`RF_sel`, `RAM_sel`, `RAM_addr_sel`).

### Fluxo de Dados (`datapath.v`)
Gerencia o tráfego físico e o processamento aritmético/lógico através das seguintes primitivas:
* **Banco de Registradores (`register_file.v`):** Instancia arranjos estruturais baseados no submódulo `registrador.v`, permitindo leituras paralelas assíncronas (`Rm`, `Rn`) e escritas síncronas (`Rd`).
* **Unidade Lógica e Aritmética (`ula.v`):** Bloco operacional que computa funções matemáticas e lógicas nativas, computando dinamicamente as flags condicionais de status Zero (`Z`) e Carry (`C`).
* **Multiplexadores (`mux_2x1.v` e `mux_4x1.v`):** Estruturas combinacionais que chaveiam a origem dos dados manipulados (valores imediatos, barramento da RAM ou saída da ULA).

### Subsistemas de Memória e Barramento
* **`ROM.v`:** Memória de programa síncrona de leitura exclusiva.
* **`RAM.v`:** Memória de dados síncrona que atua de forma compartilhada como área de dados geral e espaço físico para manipulação da pilha.
* **`wire.v`:** Arquivo dedicado à infraestrutura e roteamento dos barramentos internos de interconexão.

---

## 🗺️ ISA (Conjunto de Instruções Mapeado)

A decodificação baseia-se no campo mais significativo do registrador de instrução (`IR_data[15:12]`) para determinação do opcode principal:

| Opcode | Instrução | Operação |
|:---|:---|:---|
| `0000` (Sub `01`) | `PUSH Rd` | Decrementa o SP e escreve o valor do registrador `Rd` na RAM. |
| `0000` (Sub `10`) | `POP Rd` | Incrementa o SP e lê o valor da RAM para `Rd` (2 estágios sequenciais). |
| `0000` (bit 11=1) | `JUMP / JXX`| Desvios condicionais de fluxo avaliando as flags internas `Z` e `C`. |
| `0001` | `MOV` | Atribui um valor imediato de 8 bits a um registrador alvo. |
| `0010` | `STORE` | Armazena o dado de um registrador em um endereço físico da RAM. |
| `0011` | `LOAD` | Carrega um dado da memória RAM para um registrador específico. |
| `0100` a `1110` | `ULA OP` | Operações aritméticas e lógicas nativas da ULA (ADD, SUB, AND, CMP). |
| `1111` | `IN / OUT` | Transferência de dados via portas periféricas de E/S dedicadas (`IO_rd`, `IO_wr`). |

---

## 🚀 Fluxo de Compilação e Verificação

### 1. Preparação do Software (`programa.txt`)
A memória de programa (`ROM.v`) carrega dinamicamente as instruções compiladas em formato hexadecimal através da diretiva nativa `$readmemh`. O programa abaixo representa a rotina de validação da pilha e das portas de saída periféricas:

```hex
1B02  // MOV R3, #2  -> Inicializa R3 com o valor decimal 2
F302  // OUT R3      -> Descarrega R3 na porta de saída (out_port = 2)
0301  // PUSH R3     -> Armazena R3 (2) no topo da pilha RAM (Endereço 255)
1B04  // MOV R3, #4  -> Altera R3 com o valor decimal 4
F302  // OUT R3      -> Atualiza a porta de saída periférica (out_port = 4)
0302  // POP R3      -> Executa os dois estágios do POP, resgatando o valor 2
F302  // OUT R3      -> Imprime R3 na saída, atestando o restauro estável do dado (out_port = 2)
FFFF  // HALT        -> Satura a FSM no estado de travamento de execução