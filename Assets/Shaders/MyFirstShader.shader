Shader "MyFirstShader"{
    Properties{
        _Color("Color", color) = (1,1,0,1)
        _BaseMap("BaseMap", 2D) = "white" {}
        _NormalMap("Normal Map", 2D) = "bump" {}
        _Shininess("Shiness", float) = 32
        [Toggle(_USE_NORMALMAP)] _UseNormalMap("Use NormalMap" ,float) = 0
    }

    SubShader{

        Pass{
            HLSLPROGRAM

            #pragma vertex Vertex
            #pragma fragment Pixel

            #pragma multi_compile _ _USE_NORMALMAP 

            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Lighting.hlsl"

            half4 _Color;
            sampler2D _BaseMap;
            sampler2D _NormalMap;
            half _Shininess;

            struct Attributes{
                float4 vertex : POSITION;
                float2 uv : TEXCOORD0;
                float3 normal : NORMAL;
                #if _USE_NORMALMAP
                    float4 tangent : TANGENT;
                #endif
            };

            struct Varings{
                float4 positionCS : SV_POSITION;
                float2 uv : TEXCOORD0;
                float4 positionWS : TEXCOORD1;
                float3 normalWS : NORMAL;
                #if _USE_NORMALMAP
                    float4 tangentWS : TANGENT;
                #endif
            };
            
            //SV means "System Value"
            Varings Vertex(Attributes input){
                Varings output;
                // float4(vertex.xyz,1.0)：齐次坐标，w=1是点坐标，w=0是向量，方便使用一个统一格式的四维矩阵描述变换
                // float4 positionWS = mul(UNITY_MATRIX_M, float4(input.vertex.xyz,1.0));
                // float4 positionCS = mul(UNITY_MATRIX_VP, float4(positionWS.xyz,1.0));
                // output.positionCS = positionCS;
                output.positionCS = TransformObjectToHClip(input.vertex.xyz);
                output.uv = input.uv;
                output.positionWS = mul(UNITY_MATRIX_M, float4(input.vertex.xyz,1.0));
                output.normalWS = TransformObjectToWorldNormal(input.normal);
                #if _USE_NORMALMAP
                    output.tangentWS.xyz = TransformObjectToWorldDir(input.tangent).xyz;
                    output.tangentWS.w = input.tangent.w;
                #endif
                return output;
            }

            half4 Pixel(Varings input) : SV_TARGET{
                half4 color;
                Light light = GetMainLight();

                #if _USE_NORMALMAP
                    float3 bitangent = cross(input.normalWS, input.tangentWS.xyz) * input.tangentWS.w;
                    float3 normal = UnpackNormal(tex2D(_NormalMap, input.uv));
                    // tangent to wold
                    float3x3 TBN = float3x3(input.tangentWS.xyz, bitangent, input.normalWS);
                    float3 worldSpaceNormal = TransformTangentToWorld(normal, TBN);
                #else
                    float3 worldSpaceNormal = input.normalWS;

                #endif

                worldSpaceNormal = normalize(worldSpaceNormal);

                // half3 for color var is enough 
                half3 ambient = SampleSH(worldSpaceNormal) * 0.5;
                
                // normal dot light
                float NoL = max(0, dot(worldSpaceNormal, light.direction));

                // Phong Reflection Model
                // 使用 reflect()，效率较低
                /*
                float3 viewDir = normalize(input.positionWS - _WorldSpaceCameraPos.xyz);
                float3 reflDir = reflect(light.direction, normalWS);
                float spec = max(0, dot(viewDir, reflDir));
                spec = pow(spec,_Shininess);
                */

                // Blinn–Phong reflection model
                // 使用了一些向量运算来替代 reflect()，效率更高，但是视觉效果有微小不同
                float3 viewDir = normalize(input.positionWS.xyz - _WorldSpaceCameraPos.xyz);
                float3 hVec = normalize(light.direction - viewDir);
                float spec = max(0, dot(worldSpaceNormal, hVec));
                spec = pow(spec,_Shininess);

                half3 specularColor = half3(spec,spec,spec) * light.color.rgb;

                color.rgb = tex2D(_BaseMap, input.uv).rgb * _Color.rgb * NoL * light.color.rgb + ambient + specularColor;

                return float4(color.rgb,1);
            }

            ENDHLSL
        }
    }
}